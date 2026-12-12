import { afterEach, describe, expect, it, vi } from 'vitest'
import { fetchHello } from '../api.js'

// demo-api spec：前端消费示例接口（成功取 message；失败可区分）
describe('fetchHello', () => {
  afterEach(() => {
    vi.unstubAllGlobals()
  })

  it('returns the message from the backend', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: true,
        json: async () => ({ message: 'Hello from Spring Boot 4.2 backend' }),
      }),
    )
    await expect(fetchHello()).resolves.toBe('Hello from Spring Boot 4.2 backend')
  })

  it('rejects with status info when backend responds with an error', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: false, status: 502 }))
    await expect(fetchHello()).rejects.toThrow(/502/)
  })

  it('rejects when fetch itself fails (backend not running)', async () => {
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('Failed to fetch')))
    await expect(fetchHello()).rejects.toThrow(TypeError)
  })
})
