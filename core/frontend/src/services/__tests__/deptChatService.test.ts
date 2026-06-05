/**
 * deptChatService tests — mock axiosInstance y verifica adaptador
 * snake_case -> camelCase + clasificacion de errores.
 */
import { describe, it, expect, vi, beforeEach } from 'vitest'

// ---- Mock api/core BEFORE importing the service under test ----
const mockPost = vi.fn()
const mockGet = vi.fn()
vi.mock('../api/core', () => ({
  axiosInstance: {
    post: (...args: unknown[]) => mockPost(...args),
    get: (...args: unknown[]) => mockGet(...args),
  },
  getErrorMessage: (err: unknown, fallback = 'Error inesperado') => {
    const e = err as { message?: string; response?: { data?: { detail?: string } } }
    return e?.response?.data?.detail ?? e?.message ?? fallback
  },
  extractItems: <T,>(d: unknown) => (Array.isArray(d) ? (d as T[]) : []),
  installOptimisticLock: () => undefined,
}))

import {
  deptChatService,
  classifyDeptChatError,
  type DeptChannel,
} from '../deptChatService'

describe('deptChatService.sendMessage', () => {
  beforeEach(() => {
    mockPost.mockReset()
    mockGet.mockReset()
  })

  it('POSTs to /ingenieria-chat/chat for the ingenieria channel', async () => {
    mockPost.mockResolvedValueOnce({
      data: {
        answer: 'Resumen de normas MDCT...',
        sources: [{ source_path: 'norms/mdct.md', chunk_idx: 3, similarity: 0.91 }],
        model: 'paverbd-experts:7b',
        ms_total: 4321,
      },
    })

    const res = await deptChatService.sendMessage('ingenieria', {
      message: 'Resumeme MDCT',
      topK: 5,
    })

    expect(mockPost).toHaveBeenCalledTimes(1)
    const [endpoint, body] = mockPost.mock.calls[0]
    expect(endpoint).toBe('/ingenieria-chat/chat')
    expect(body).toMatchObject({ message: 'Resumeme MDCT', top_k: 5 })
    // camelCase adapter applied
    expect(res.answer).toBe('Resumen de normas MDCT...')
    expect(res.model).toBe('paverbd-experts:7b')
    expect(res.msTotal).toBe(4321)
    expect(res.sources).toEqual([
      { sourcePath: 'norms/mdct.md', chunkIdx: 3, similarity: 0.91 },
    ])
  })

  it('POSTs to /security-ai/chat and surfaces defensive metadata', async () => {
    mockPost.mockResolvedValueOnce({
      data: {
        response: 'High risk IoC, suggest quarantine',
        model: 'security-defender:13b',
        ms_total: 9876,
        safety_checked: true,
        classification: 'CRITICAL',
        adr_references: ['ADR-036', 'ADR-025'],
      },
    })

    const res = await deptChatService.sendMessage('security', {
      message: 'Analyze IoC ...',
      context: 'sha256:abc',
    })

    const [endpoint, body] = mockPost.mock.calls[0]
    expect(endpoint).toBe('/security-ai/chat')
    expect(body).toMatchObject({ message: 'Analyze IoC ...', context: 'sha256:abc' })
    // adapter falls back to 'response' field when 'answer' is missing
    expect(res.answer).toBe('High risk IoC, suggest quarantine')
    expect(res.safetyChecked).toBe(true)
    expect(res.classification).toBe('CRITICAL')
    expect(res.adrReferences).toEqual(['ADR-036', 'ADR-025'])
  })

  it('omits history when empty and includes it when provided', async () => {
    mockPost.mockResolvedValue({
      data: { answer: '', sources: [], model: 'x', ms_total: 1 },
    })

    await deptChatService.sendMessage('ingenieria', { message: 'q' })
    expect(mockPost.mock.calls[0][1]).not.toHaveProperty('history')

    await deptChatService.sendMessage('ingenieria', {
      message: 'q2',
      history: [
        { role: 'user', content: 'prev1' },
        { role: 'assistant', content: 'reply1' },
      ],
    })
    expect(mockPost.mock.calls[1][1]).toMatchObject({
      history: [
        { role: 'user', content: 'prev1' },
        { role: 'assistant', content: 'reply1' },
      ],
    })
  })
})

describe('deptChatService.getHealth', () => {
  beforeEach(() => {
    mockPost.mockReset()
    mockGet.mockReset()
  })

  it.each<DeptChannel>(['ingenieria', 'security'])(
    'returns parsed health for %s channel',
    async (channel) => {
      mockGet.mockResolvedValueOnce({
        data: {
          ok: true,
          model: 'qwen2.5:7b',
          model_loaded: true,
          last_error: null,
          ms_response_avg: 2200,
        },
      })
      const h = await deptChatService.getHealth(channel)
      expect(h.ok).toBe(true)
      expect(h.modelLoaded).toBe(true)
      expect(h.msResponseAvg).toBe(2200)
      expect(mockGet.mock.calls[0][0]).toContain(
        channel === 'ingenieria' ? '/ingenieria-chat/health' : '/security-ai/health',
      )
    },
  )

  it('returns fallback health when the box is unreachable', async () => {
    mockGet.mockRejectedValueOnce(new Error('network down'))
    const h = await deptChatService.getHealth('ingenieria')
    expect(h.ok).toBe(false)
    expect(h.modelLoaded).toBe(false)
    expect(h.lastError).toBe('unreachable')
  })
})

describe('classifyDeptChatError', () => {
  const cases: Array<{ name: string; err: unknown; expectedKey: string }> = [
    {
      name: 'timeout (ECONNABORTED)',
      err: { code: 'ECONNABORTED', message: 'timeout' },
      expectedKey: 'deptChat.errors.timeout',
    },
    {
      name: '401 unauthorized',
      err: { response: { status: 401 } },
      expectedKey: 'deptChat.errors.unauthorized',
    },
    {
      name: '403 forbidden',
      err: { response: { status: 403 } },
      expectedKey: 'deptChat.errors.forbidden',
    },
    {
      name: '404 not found',
      err: { response: { status: 404 } },
      expectedKey: 'deptChat.errors.notFound',
    },
    {
      name: '429 rate limit',
      err: { response: { status: 429 } },
      expectedKey: 'deptChat.errors.rateLimit',
    },
    {
      name: '503 model loading',
      err: { response: { status: 503 } },
      expectedKey: 'deptChat.errors.modelLoading',
    },
    {
      name: '500 server error',
      err: { response: { status: 500 } },
      expectedKey: 'deptChat.errors.server',
    },
    {
      name: 'no response (network)',
      err: { message: 'no response' },
      expectedKey: 'deptChat.errors.network',
    },
  ]

  it.each(cases)('maps $name to the right i18n key', ({ err, expectedKey }) => {
    const info = classifyDeptChatError(err)
    expect(info.i18nKey).toBe(expectedKey)
  })
})
