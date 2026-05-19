// INTENTIONALLY BAD - DO NOT COPY

import { setCookie } from 'hono/cookie'
import type { Context } from 'hono'

// Insecure cookie defaults
export function setSessionBad(c: Context, token: string) {
  setCookie(c, 'session', token)                                // anti-pattern 45: missing httpOnly/secure/sameSite/path
}

// SameSite=None without Secure (browser silently drops)
export function setSessionWorse(c: Context, token: string) {
  setCookie(c, 'session', token, { sameSite: 'None' })          // anti-pattern 46
}
