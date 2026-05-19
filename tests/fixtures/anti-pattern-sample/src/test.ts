// INTENTIONALLY BAD - DO NOT COPY

import request from 'supertest'   // anti-pattern: supertest needs a Node server
import app from './index'

describe('GET /', () => {
  it('returns 200', () => {
    request(app).get('/').expect(200)
  })
})
