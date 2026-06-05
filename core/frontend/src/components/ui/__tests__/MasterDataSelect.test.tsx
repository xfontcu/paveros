/**
 * MasterDataSelect tests — Sprint Wrappers Pilar 2 Zero-Typing
 */
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen, waitFor } from '@testing-library/react'

// Mock axios api ANTES de importar el componente
vi.mock('../../../api/common/httpClient', () => ({
  api: {
    get: vi.fn(),
  },
}))

import { api } from '../../../api/common/httpClient'
import { MasterDataSelect, clearMasterDataCache } from '../MasterDataSelect'

const mockedGet = api.get as unknown as ReturnType<typeof vi.fn>

beforeEach(() => {
  clearMasterDataCache()
  mockedGet.mockReset()
})

describe('MasterDataSelect', () => {
  it('renders + fetches options from endpoint', async () => {
    mockedGet.mockResolvedValueOnce({
      data: [
        { id: 'm1', name: 'Acero S355' },
        { id: 'm2', name: 'Acero 1.2379' },
      ],
    })

    render(<MasterDataSelect endpoint="materials" placeholder="Pick material" />)

    await waitFor(() => {
      expect(mockedGet).toHaveBeenCalledTimes(1)
    })
    // Endpoint sin '/' -> prefijo '/masters/'
    expect(mockedGet).toHaveBeenCalledWith('/masters/materials', expect.any(Object))
    // El placeholder aparece visible mientras no haya seleccion
    expect(screen.getByText('Pick material')).toBeInTheDocument()
  })

  it('caches identical requests within cacheTimeMs', async () => {
    mockedGet.mockResolvedValue({ data: [{ id: 'a', name: 'A' }] })

    const first = render(
      <MasterDataSelect endpoint="materials" filterBy={{ status: 'active' }} />,
    )
    await waitFor(() => expect(mockedGet).toHaveBeenCalledTimes(1))
    first.unmount()

    // Mismo endpoint + mismo filterBy -> debe servir desde cache (sin nuevo fetch)
    const second = render(
      <MasterDataSelect endpoint="materials" filterBy={{ status: 'active' }} />,
    )
    await new Promise((r) => setTimeout(r, 30))
    expect(mockedGet).toHaveBeenCalledTimes(1)
    second.unmount()
  })

  it('renders error state when fetch fails', async () => {
    mockedGet.mockRejectedValueOnce(new Error('Network down'))

    render(<MasterDataSelect endpoint="materials" />)

    await waitFor(() => {
      expect(screen.getByTestId('master-data-select-error')).toBeInTheDocument()
    })
    expect(screen.getByTestId('master-data-select-error')).toHaveTextContent('Network down')
  })

  it('renders zeroTypingExempt attribute without warning', async () => {
    mockedGet.mockResolvedValueOnce({ data: [] })

    const { container } = render(
      <MasterDataSelect endpoint="materials" zeroTypingExempt data-testid="mds-exempt" />,
    )
    await waitFor(() => expect(mockedGet).toHaveBeenCalled())

    // Atributo data-zero-typing-exempt presente -> linter Zero-Typing lo respeta
    const el = container.querySelector('[data-zero-typing-exempt="true"]')
    expect(el).not.toBeNull()
  })
})
