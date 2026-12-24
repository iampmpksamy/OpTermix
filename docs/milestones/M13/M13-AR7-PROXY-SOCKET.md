# M13, AR-7: only the proxy names the client address (2026-12-24)

The owner accepted AR-7 on 2026-12-24 as a stop-gap, on the condition that the proxy hop is closed before a release offers
PostgreSQL (#250). This closes it in the code and the installer. It is not released, and **the live Hub still runs the old way**.

**The risk.** The Hub believed the client address in a header when the request came from the proxy's IP address. Every program on the
host reaches the published port from that same address, so each of them could choose the address used for the sign-in limit, Sessions
and the audit log.

**The closing.** `OPTERMIX_HUB_PROXY_SOCKET` makes the Hub listen on a Unix socket too. The kernel says which user is at the other end
(`SO_PEERCRED`); only `OPTERMIX_HUB_PROXY_UID` (default 0) is let in, anybody else is hung up on and logged. A client-address header
counts there and nowhere else. mTLS was the other option of the plan: it needs certificates that somebody renews, and gives no more on
one host.

| Rule | Where |
|---|---|
| The socket and `OPTERMIX_HUB_TRUSTED_PROXIES` exclude each other | the Hub does not start |
| The proxy is not the Hub's own user (its terminals are) and not uid 65534 (the kernel's name for "unknown") | the Hub does not start |
| No move to PostgreSQL, and no install on it, while an address is trusted | `move-database.sh`, `install.sh`; a Hub started otherwise only warns |

**Tests.** Three unit tests in `proxy.rs` and `config.rs`. `scripts/m13/proxy-test.sh` with the real Compose file and Caddy (in CI, job
`self-host-image`): 16 pass, 0 fail. The install drill has the refusal of the move: 34 pass, 0 fail.

**What stays.** Root on the host, and a container that runs as root and is given the socket's folder. A program running as the Hub's own
user can replace the socket file and pose as the Hub to the proxy; it could always stop the Hub as well (AR-2, separated in M17).
cloudflared over the socket is documented and not yet tried; the live Hub's move is where it will be.
