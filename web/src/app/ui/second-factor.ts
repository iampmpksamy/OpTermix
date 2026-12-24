import { ChangeDetectionStrategy, Component, OnInit, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Api, ApiError } from '../core/api';
import { errorText } from '../core/notices';
import { Autofocus } from './autofocus';
import { QrCode } from './qr';

interface MfaState {
  available: boolean;
  totp: boolean;
  recovery_codes_left: number;
}

/** Settings › Account: the authenticator app beside the password (M13-S8). The secret and the recovery codes are shown once and kept
 *  only in this component until the person is done with them. */
@Component({
  selector: 'rea-second-factor',
  imports: [FormsModule, Autofocus, QrCode],
  changeDetection: ChangeDetectionStrategy.OnPush,
  styles: [
    `
      :host { display: flex; flex-direction: column; gap: 12px; }
      .enrol { display: flex; flex-wrap: wrap; gap: 20px; align-items: flex-start; }
      rea-qr { width: 200px; flex: 0 0 auto; }
      .side { flex: 1 1 260px; display: flex; flex-direction: column; gap: 12px; }
      .secret { font: 14px var(--mono); overflow-wrap: anywhere; user-select: all; }
      .codes { display: grid; grid-template-columns: repeat(auto-fill, minmax(190px, 1fr)); gap: 6px 16px; margin: 0; padding: 0; list-style: none; font: 14px var(--mono); }
      .row { display: flex; flex-wrap: wrap; gap: 8px; }
    `,
  ],
  template: `
    @if (codes(); as list) {
      <p class="hint">Keep these recovery codes somewhere other than your phone. Each one signs you in once when you do not have the app. They are not shown again.</p>
      <ul class="codes" aria-label="Recovery codes">@for (c of list; track c) { <li>{{ c }}</li> }</ul>
      <div class="row">
        <button type="button" class="btn" (click)="copy(list)">{{ copied() ? 'Copied' : 'Copy' }}</button>
        <button type="button" class="btn primary" (click)="codes.set(null)">I have saved them</button>
      </div>
    } @else if (offer(); as o) {
      <div class="enrol">
        <rea-qr [text]="o.otpauth_uri" label="QR code for your authenticator app" />
        <form class="side" (ngSubmit)="confirm()">
          <p class="hint">Scan this with an authenticator app, or type the key into it. Then enter the six digits it shows.</p>
          <span class="secret" aria-label="Key">{{ o.secret }}</span>
          <label class="field"><span>Code from the app</span>
            <input name="code" [(ngModel)]="code" inputmode="numeric" autocomplete="one-time-code" maxlength="7" required reaAutofocus /></label>
          <div class="row">
            <button type="button" class="btn" (click)="cancel()">Cancel</button>
            <button type="submit" class="btn primary" [disabled]="busy() || code.replaceAll(' ', '').length !== 6">Turn on</button>
          </div>
        </form>
      </div>
    } @else if (state(); as s) {
      @if (!s.available) {
        <p class="hint">A Hub that keeps its data in PostgreSQL can ask for a code from your phone as well as your password. This Hub does not.</p>
      } @else if (s.totp) {
        <p class="hint">On. Signing in, confirming your password and changing it ask for a code. {{ s.recovery_codes_left }} recovery {{ s.recovery_codes_left === 1 ? 'code is' : 'codes are' }} left.</p>
        <div class="row">
          <button type="button" class="btn" [disabled]="busy()" (click)="renew()">New recovery codes</button>
          <button type="button" class="btn danger" [disabled]="busy()" (click)="remove()">Turn off</button>
        </div>
      } @else {
        <p class="hint">Off. When it is on, your password alone no longer signs anyone in: a code from an app on your phone is needed too.</p>
        <div><button type="button" class="btn primary" [disabled]="busy()" (click)="begin()">Set up</button></div>
      }
    }
    @if (message()) { <p class="hint" role="status">{{ message() }}</p> }
  `,
})
export class SecondFactor implements OnInit {
  private api = inject(Api);
  protected state = signal<MfaState | null>(null);
  protected offer = signal<{ enrolment_id: string; secret: string; otpauth_uri: string } | null>(null);
  protected codes = signal<string[] | null>(null);
  protected copied = signal(false);
  protected message = signal('');
  protected busy = signal(false);
  protected code = '';

  ngOnInit() {
    return this.load();
  }

  private async load() {
    try {
      this.state.set(await this.api.v2<MfaState>('GET', '/auth/mfa'));
    } catch (e) {
      this.message.set((e as ApiError).code === 'not_available' ? 'This Hub does not offer this yet.' : errorText(e));
    }
  }

  private async run(f: () => Promise<void>) {
    this.busy.set(true);
    this.message.set('');
    try {
      await f();
    } catch (e) {
      if ((e as ApiError).code !== 'reauth_cancelled') this.message.set(errorText(e));
    } finally {
      this.busy.set(false);
    }
  }

  protected begin() {
    return this.run(async () => this.offer.set(await this.api.v2('POST', '/auth/mfa/totp', {}, { reason: 'Setting up an authenticator app needs your password' })));
  }

  protected confirm() {
    return this.run(async () => {
      const code = this.code;
      this.code = '';
      const r = await this.api.v2<{ codes: string[] }>('POST', '/auth/mfa/totp/confirm', { enrolment_id: this.offer()!.enrolment_id, code }, { reason: 'Turning on the authenticator app needs your password' });
      this.offer.set(null);
      this.show(r.codes, 'It is on. Every other browser was signed out.');
      await this.load();
    });
  }

  protected cancel() {
    this.offer.set(null);
    this.code = '';
    this.message.set('Nothing was changed. Delete the entry in your app.');
  }

  protected renew() {
    return this.run(async () => {
      const r = await this.api.v2<{ codes: string[] }>('POST', '/auth/recovery-codes', {}, { reason: 'New recovery codes need your password' });
      this.show(r.codes, 'The earlier recovery codes no longer work.');
      await this.load();
    });
  }

  protected remove() {
    return this.run(async () => {
      await this.api.v2('DELETE', '/auth/mfa/totp', undefined, { reason: 'Turning off the authenticator app needs your password' });
      await this.load();
      this.message.set('It is off. Your password alone signs you in.');
    });
  }

  private show(codes: string[], message: string) {
    this.copied.set(false);
    this.codes.set(codes);
    this.message.set(message);
  }

  protected async copy(list: string[]) {
    try {
      await navigator.clipboard.writeText(list.join('\n'));
      this.copied.set(true);
    } catch {
      this.message.set('This browser did not allow copying: write them down or select them.');
    }
  }
}
