package com.optermix.app

import android.content.Context
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextClearance
import androidx.compose.ui.test.performTextInput
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.optermix.app.device.DeviceKey
import com.optermix.app.device.HubStore
import com.optermix.app.notify.Notifier
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * M12 E2E-25 (#234), "a paired phone reconnects without re-pairing": one step of
 * `scripts/m12/phone-upgrade-drill.sh`, which swaps the sandbox Hub's image between the steps
 * (old → new → old → new on the same data). Unlike [PairingFlowTest] nothing is cleared between
 * runs: the pairing made by `pair` must survive the Hub upgrade.
 *
 * Arguments (`am instrument -e <name> <value>`): `hub` (http://127.0.0.1:<port> through
 * `adb reverse`), `ownerPassword`, and for `afterUpgrade` the `deviceId` that `pair` printed.
 * Without `hub` every step is skipped, so a plain `connectedDebugAndroidTest` run passes them by.
 */
@RunWith(AndroidJUnit4::class)
class UpgradeReconnectTest {
    @get:Rule
    val rule = createEmptyComposeRule()

    private val args = InstrumentationRegistry.getArguments()
    private val hub: String = args.getString("hub").orEmpty()
    private val context: Context get() = InstrumentationRegistry.getInstrumentation().targetContext
    private var scenario: ActivityScenario<MainActivity>? = null

    /** The owner's browser (cookie, Origin, CSRF token), as in [PairingFlowTest]. */
    private class Owner(private val base: String, password: String) {
        private val http = OkHttpClient()
        private var cookie = ""
        private var csrf = ""

        init {
            val res = http.newCall(Request.Builder().url("$base/api/v1/auth/login").header("Origin", base)
                .post(JSONObject().put("username", "owner").put("password", password).toString().toRequestBody(JSON)).build()).execute()
            res.use {
                check(it.isSuccessful) { "owner sign-in: ${it.code}" }
                cookie = it.header("Set-Cookie").orEmpty().substringBefore(';')
                csrf = JSONObject(it.body.string()).getString("csrf")
            }
            call("POST", "/api/v2/auth/reauth", JSONObject().put("password", password))
        }

        fun call(method: String, path: String, body: JSONObject? = null): Pair<Int, String> {
            val request = Request.Builder().url(base + path).header("Origin", base).header("Cookie", cookie).header("x-csrf-token", csrf)
                .method(method, if (method == "GET") null else (body?.toString() ?: "{}").toRequestBody(JSON)).build()
            return http.newCall(request).execute().use { it.code to it.body.string() }
        }

        fun json(method: String, path: String, body: JSONObject? = null) = JSONObject(call(method, path, body).second)
        fun devices(): List<JSONObject> = JSONArray(call("GET", "/api/v2/devices").second).let { a -> (0 until a.length()).map { a.getJSONObject(it) } }
        fun pending(): JSONArray = json("GET", "/api/v2/pairing/requests").getJSONArray("requests")

        companion object {
            val JSON = "application/json".toMediaType()
        }
    }

    @Before
    fun start() {
        assumeTrue("no sandbox Hub given (argument hub)", hub.isNotEmpty())
    }

    @After
    fun stop() {
        scenario?.close()
    }

    private fun screen(): String = runCatching {
        rule.onAllNodes(androidx.compose.ui.test.isRoot()).fetchSemanticsNodes().flatMap { root ->
            fun texts(n: androidx.compose.ui.semantics.SemanticsNode): List<String> =
                (n.config.getOrNull(SemanticsProperties.Text)?.map { it.text } ?: emptyList()) + n.children.flatMap(::texts)
            texts(root)
        }.joinToString(" | ")
    }.getOrElse { "(no screen: ${it.message})" }

    private fun waitFor(tag: String, ms: Long = 25_000) = try {
        rule.waitUntil(ms) { rule.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }
    } catch (e: androidx.compose.ui.test.ComposeTimeoutException) {
        throw AssertionError("no '$tag' after $ms ms; the screen shows: ${screen()}", e)
    }

    private fun waitForStatus(text: String, ms: Long = 25_000) = try {
        rule.waitUntil(ms) {
            rule.onAllNodesWithTag("status").fetchSemanticsNodes().any { n -> n.config.getOrNull(SemanticsProperties.Text)?.any { it.text.contains(text) } == true }
        }
    } catch (e: androidx.compose.ui.test.ComposeTimeoutException) {
        throw AssertionError("no status '$text' after $ms ms; the screen shows: ${screen()}", e)
    }

    /** The Hub panel says Connected, also after a fresh signed check of the pinned Hub key. */
    private fun connected() {
        waitFor("home")
        rule.onNodeWithTag("hub_button").performClick()
        waitFor("paired_title")
        waitForStatus("Connected")
        rule.onNodeWithTag("check_button").performClick()
        waitForStatus("Connected")
    }

    /** Step 1 (old Hub): a clean device pairs; prints `DEVICE_ID=<id>` for the next steps. */
    @Test
    fun pair() {
        val owner = Owner(hub, args.getString("ownerPassword").orEmpty())
        assertEquals(200, owner.call("PUT", "/api/v2/settings/ecosystem", JSONObject().put("mobile_enabled", true)).first)
        DeviceKey.delete()
        HubStore(context).clear()
        Notifier.setEnabled(context, false)
        scenario = ActivityScenario.launch(MainActivity::class.java)
        owner.call("DELETE", "/api/v2/pairing/windows/current")
        val code = owner.json("POST", "/api/v2/pairing/windows").getString("code")
        waitFor("hub_address")
        rule.onNodeWithTag("hub_address").performTextInput(hub)
        rule.onNodeWithTag("pairing_code").performTextInput(code)
        rule.onNodeWithTag("device_name").performTextClearance()
        rule.onNodeWithTag("device_name").performTextInput("E2E-25 tablet")
        rule.onNodeWithTag("pair_button").performScrollTo().performClick()
        waitFor("fingerprint")
        val fingerprint = DeviceKey.load()!!.fingerprint
        val pending = owner.pending()
        val request = (0 until pending.length()).map { pending.getJSONObject(it) }.single { it.getString("fingerprint") == fingerprint }
        assertEquals(200, owner.call("POST", "/api/v2/pairing/requests/${request.getString("request_id")}/approve", JSONObject().put("fingerprint_confirmed", true)).first)
        connected()
        val deviceId = HubStore(context).paired()!!.deviceId
        assertTrue(owner.devices().single { it.getString("device_id") == deviceId }.getBoolean("online"))
        println("DEVICE_ID=$deviceId")
        InstrumentationRegistry.getInstrumentation().sendStatus(0, android.os.Bundle().apply { putString("DEVICE_ID", deviceId) })
    }

    /**
     * Step 2 (after each image swap): the app, started anew, is still paired as the same device
     * with the same key, reaches the Hub (its pinned key checked), the Hub lists it online, and
     * nothing asked to pair again.
     */
    @Test
    fun afterUpgrade() {
        val want = args.getString("deviceId").orEmpty()
        assumeTrue("no deviceId given", want.isNotEmpty())
        val owner = Owner(hub, args.getString("ownerPassword").orEmpty())
        val stored = HubStore(context).paired()
        assertEquals("still paired as the same device", want, stored?.deviceId)
        val key = DeviceKey.load()!!
        scenario = ActivityScenario.launch(MainActivity::class.java)
        connected()
        val device = owner.devices().single { it.getString("device_id") == want }
        assertEquals("the same key", key.fingerprint, device.getString("pubkey_fpr"))
        rule.waitUntil(20_000) { owner.devices().single { it.getString("device_id") == want }.getBoolean("online") }
        assertEquals("no new pairing request", 0, owner.pending().length())
    }

    /** Last step: the drill's pairing is removed from the device. */
    @Test
    fun forget() {
        Notifier.setEnabled(context, false)
        DeviceKey.delete()
        HubStore(context).clear()
    }
}
