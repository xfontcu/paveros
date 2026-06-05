/**
 * useDeptChat tests — verifica el ciclo enviar/respuesta y manejo de error.
 */
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { renderHook, act, waitFor } from '@testing-library/react'

// Stub the underlying service
const sendMessageMock = vi.fn()
const getHealthMock = vi.fn()
vi.mock('../../services/deptChatService', async () => {
  // Keep the real classifier for error key assertions
  const actual = await vi.importActual<typeof import('../../services/deptChatService')>(
    '../../services/deptChatService',
  )
  return {
    ...actual,
    deptChatService: {
      sendMessage: (...args: unknown[]) => sendMessageMock(...args),
      getHealth: (...args: unknown[]) => getHealthMock(...args),
    },
  }
})

import { useDeptChat } from '../useDeptChat'

beforeEach(() => {
  sendMessageMock.mockReset()
  getHealthMock.mockReset()
  getHealthMock.mockResolvedValue({
    ok: true,
    model: 'qwen2.5:7b',
    modelLoaded: true,
    lastError: null,
    msResponseAvg: 1000,
  })
})

describe('useDeptChat', () => {
  it('starts empty + loads health for the initial channel', async () => {
    const { result } = renderHook(() => useDeptChat('ingenieria'))
    expect(result.current.messages).toEqual([])
    expect(result.current.loading).toBe(false)
    expect(result.current.channel).toBe('ingenieria')
    await waitFor(() => expect(result.current.health?.ok).toBe(true))
  })

  it('appends user + assistant messages on successful send', async () => {
    sendMessageMock.mockResolvedValueOnce({
      answer: 'Respuesta IA',
      sources: [{ sourcePath: 'a.md', chunkIdx: 0, similarity: 0.8 }],
      model: 'qwen2.5:7b',
      msTotal: 1234,
    })

    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('hola')
    })

    expect(result.current.messages).toHaveLength(2)
    expect(result.current.messages[0]).toMatchObject({ role: 'user', content: 'hola' })
    expect(result.current.messages[1]).toMatchObject({
      role: 'assistant',
      content: 'Respuesta IA',
      model: 'qwen2.5:7b',
      msTotal: 1234,
    })
    expect(result.current.loading).toBe(false)
    expect(result.current.errorI18nKey).toBeNull()
  })

  it('ignores empty / whitespace-only messages', async () => {
    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('   ')
    })
    expect(sendMessageMock).not.toHaveBeenCalled()
    expect(result.current.messages).toEqual([])
  })

  it('appends system error message + sets errorI18nKey when send fails', async () => {
    sendMessageMock.mockRejectedValueOnce({
      response: { status: 503 },
      message: 'model loading',
    })

    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('q')
    })

    expect(result.current.messages).toHaveLength(2) // user + system error
    expect(result.current.messages[0].role).toBe('user')
    expect(result.current.messages[1].role).toBe('system')
    expect(result.current.messages[1].errorI18nKey).toBe('deptChat.errors.modelLoading')
    expect(result.current.errorI18nKey).toBe('deptChat.errors.modelLoading')
    expect(result.current.loading).toBe(false)
  })

  it('clearMessages wipes only the active channel', async () => {
    sendMessageMock.mockResolvedValueOnce({
      answer: 'reply',
      sources: [],
      model: 'm',
      msTotal: 100,
    })

    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('hi')
    })
    expect(result.current.messages.length).toBeGreaterThan(0)

    act(() => {
      result.current.clearMessages()
    })
    expect(result.current.messages).toEqual([])
  })

  it('switching channel preserves per-channel history', async () => {
    // 1) Send on ingenieria
    sendMessageMock.mockResolvedValueOnce({
      answer: 'eng-reply',
      sources: [],
      model: 'm',
      msTotal: 1,
    })
    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('q-eng')
    })
    expect(result.current.messages.map((m) => m.content)).toEqual(['q-eng', 'eng-reply'])

    // 2) Switch to security: messages list should be empty (independent state)
    act(() => result.current.setChannel('security'))
    await waitFor(() => expect(result.current.channel).toBe('security'))
    expect(result.current.messages).toEqual([])

    // 3) Switch back to ingenieria: original messages restored
    act(() => result.current.setChannel('ingenieria'))
    expect(result.current.messages.map((m) => m.content)).toEqual(['q-eng', 'eng-reply'])
  })

  it('sends previous turns as history on subsequent messages', async () => {
    sendMessageMock
      .mockResolvedValueOnce({ answer: 'r1', sources: [], model: 'm', msTotal: 1 })
      .mockResolvedValueOnce({ answer: 'r2', sources: [], model: 'm', msTotal: 1 })

    const { result } = renderHook(() => useDeptChat('ingenieria'))
    await act(async () => {
      await result.current.sendMessage('q1')
    })
    await act(async () => {
      await result.current.sendMessage('q2')
    })

    // First call: no prior history
    expect(sendMessageMock.mock.calls[0][1].history).toEqual([])
    // Second call: prior user + assistant turn forwarded
    expect(sendMessageMock.mock.calls[1][1].history).toEqual([
      { role: 'user', content: 'q1' },
      { role: 'assistant', content: 'r1' },
    ])
  })
})
