import { TestBed } from '@angular/core/testing';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { Api, ApiError } from '../core/api';
import { StepUp } from '../core/stepup';
import { StepUpDialog } from './dialogs';
import { SecondFactor } from './second-factor';

const settle = () => new Promise((r) => setTimeout(r));

describe('second factor', () => {
  it('shows the QR code, asks for a code, shows the recovery codes once', async () => {
    let on = false;
    const calls: unknown[] = [];
    const v2 = vi.fn(async (method: string, path: string, body?: unknown) => {
      calls.push([method, path, body]);
      if (path === '/auth/mfa') return { available: true, totp: on, recovery_codes_left: on ? 10 : 0 };
      if (path === '/auth/mfa/totp') return { enrolment_id: 'e1', secret: 'GEZDGNBVGY3TQOJQ', otpauth_uri: 'otpauth://totp/x' };
      on = true;
      return { codes: ['AAAA-BBBB-CCCC-DDDD', 'EEEE-FFFF-GGGG-HHHH'] };
    });
    await TestBed.configureTestingModule({ imports: [SecondFactor], providers: [{ provide: Api, useValue: { v2 } }] }).compileComponents();
    const f = TestBed.createComponent(SecondFactor);
    const text = () => f.nativeElement.textContent as string;
    const button = (t: string) => (Array.from(f.nativeElement.querySelectorAll('button')) as HTMLButtonElement[]).find((b) => b.textContent!.includes(t))!;
    const next = async () => { await settle(); f.detectChanges(); await f.whenStable(); f.detectChanges(); };
    f.detectChanges(); await next();
    expect(text()).toContain('your password alone no longer signs anyone in');
    button('Set up').click(); await next();
    expect(f.nativeElement.querySelector('rea-qr svg')).not.toBeNull();
    expect(text()).toContain('GEZDGNBVGY3TQOJQ');
    const input: HTMLInputElement = f.nativeElement.querySelector('input');
    expect(button('Turn on').disabled).toBe(true);
    input.value = '123 456'; input.dispatchEvent(new Event('input')); await next();
    f.nativeElement.querySelector('form').dispatchEvent(new Event('submit')); await next();
    expect(calls).toContainEqual(['POST', '/auth/mfa/totp/confirm', { enrolment_id: 'e1', code: '123 456' }]);
    expect(text()).toContain('AAAA-BBBB-CCCC-DDDD');
    expect(text()).not.toContain('GEZDGNBVGY3TQOJQ');
    button('I have saved them').click(); await next();
    expect(text()).not.toContain('AAAA-BBBB');
    expect(text()).toContain('10 recovery codes are left');
  });
});

describe('step-up with a second factor', () => {
  beforeEach(() => TestBed.configureTestingModule({ imports: [StepUpDialog] }));

  it('asks for the password once, then for a code until it is right', async () => {
    const api = TestBed.inject(Api), step = TestBed.inject(StepUp);
    const sent: unknown[] = [];
    vi.spyOn(api as any, 'send').mockImplementation(async (...a: unknown[]) => {
      const b = a[2] as { password: string; code?: string };
      sent.push(b);
      if (!b.code) throw new ApiError(401, 'second_factor_required', 'code');
      if (b.code !== '222222') throw new ApiError(401, 'bad_credentials', 'wrong');
      return { status: 200, body: {}, etag: null };
    });
    const f = TestBed.createComponent(StepUpDialog);
    const title = () => { f.detectChanges(); return f.nativeElement.querySelector('h3')?.textContent; };
    const done = api.stepUp('Because');
    expect(title()).toBe('Confirm your password');
    step.submit('pw'); await settle();
    expect(title()).toBe('Enter your code');
    step.submit('111111'); await settle();
    expect(title()).toBe('Enter your code');
    expect(f.nativeElement.querySelector('[role=alert]').textContent).toContain('used already');
    step.submit('222222');
    expect(await done).toBe(true);
    expect(sent).toEqual([{ password: 'pw' }, { password: 'pw', code: '111111' }, { password: 'pw', code: '222222' }]);
    expect(step.prompt()).toBeNull();
  });
});
