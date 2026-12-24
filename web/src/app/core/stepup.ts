import { Injectable, signal } from '@angular/core';

export interface StepUpPrompt {
  /** Why it is asked ("Approving a device needs your password"). */
  reason: string;
  /** The password was right and a code of the second factor is asked now. */
  code: boolean;
  error: string;
  busy: boolean;
}

/**
 * The step-up prompt (contract client_sync_api: `403 reauth_required` → password, and a code when
 * the Hub asks for one → `POST /api/v2/auth/reauth` → the request once more). The dialog is
 * `ui/dialogs.ts`; what is typed lives only in that dialog's field and in the step-up under way.
 */
@Injectable({ providedIn: 'root' })
export class StepUp {
  readonly prompt = signal<StepUpPrompt | null>(null);
  private pending: ((typed: string | null) => void) | null = null;

  /** Asks for the password, or for a code; null when the person cancels. */
  ask(reason: string, error = '', code = false): Promise<string | null> {
    this.pending?.(null);
    this.prompt.set({ reason, error, code, busy: false });
    return new Promise((resolve) => (this.pending = resolve));
  }

  submit(typed: string) {
    const p = this.prompt();
    if (p) this.prompt.set({ ...p, busy: true, error: '' });
    const r = this.pending;
    this.pending = null;
    r?.(typed);
  }

  cancel() {
    const r = this.pending;
    this.pending = null;
    this.prompt.set(null);
    r?.(null);
  }

  done() {
    this.prompt.set(null);
  }
}
