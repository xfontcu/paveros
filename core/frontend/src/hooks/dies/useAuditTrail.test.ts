import { renderHook, waitFor } from '@testing-library/react';
import useAuditTrail from './useAuditTrail';
import * as auditService from '../../services/api';

jest.mock('../../services/api');

describe('useAuditTrail Hook', () => {
  const mockAuditTrail = {
    items: [
      {
        id: '1',
        action: 'create',
        user: 'user@example.com',
        timestamp: '2026-01-01T10:00:00Z',
        details: {},
      },
      {
        id: '2',
        action: 'update',
        user: 'user@example.com',
        timestamp: '2026-01-02T11:00:00Z',
        details: {},
      },
    ],
    total: 2,
    page: 1,
    per_page: 50,
  };

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('fetches audit trail on mount', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.items).toEqual(mockAuditTrail.items);
    });
  });

  it('sets loading state while fetching', async () => {
    (auditService.getAuditTrail as jest.Mock).mockImplementation(
      () => new Promise(() => {})
    );

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    expect(result.current.loading).toBe(true);
  });

  it('sets error state on fetch failure', async () => {
    const error = new Error('Network error');
    (auditService.getAuditTrail as jest.Mock).mockRejectedValue(error);

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.error).toBeDefined();
    });
  });

  it('filters audit trail by action_type', async () => {
    (auditService.getAuditTrail as jest.Mock)
      .mockResolvedValueOnce(mockAuditTrail)
      .mockResolvedValueOnce({
        ...mockAuditTrail,
        items: [mockAuditTrail.items[0]],
        total: 1,
      });

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.items.length).toBe(2);
    });

    // Apply filter
    result.current.filterByAction?.('create');

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledWith(
        'die-id-123',
        expect.objectContaining({ action_type: 'create', page: 1 })
      );
    });

    await waitFor(() => {
      expect(result.current.items.length).toBe(1);
      expect(result.current.items[0].action).toBe('create');
    });
  });

  it('paginates through audit trail', async () => {
    const page1 = {
      ...mockAuditTrail,
      items: [mockAuditTrail.items[0]],
      page: 1,
      total: 100,
    };

    const page2 = {
      ...mockAuditTrail,
      items: [mockAuditTrail.items[1]],
      page: 2,
      total: 100,
    };

    (auditService.getAuditTrail as jest.Mock)
      .mockResolvedValueOnce(page1)
      .mockResolvedValueOnce(page2);

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.page).toBe(1);
      expect(result.current.items.length).toBe(1);
    });

    // Go to next page
    result.current.nextPage?.();

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledWith(
        'die-id-123',
        expect.objectContaining({ page: 2 })
      );
    });

    await waitFor(() => {
      expect(result.current.page).toBe(2);
      expect(result.current.items[0].id).toBe('2');
    });
  });

  it('provides pagination info', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.total).toBe(2);
      expect(result.current.perPage).toBe(50);
      expect(result.current.page).toBe(1);
    });
  });

  it('handles empty audit trail', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue({
      items: [],
      total: 0,
      page: 1,
      per_page: 50,
    });

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(result.current.items).toEqual([]);
      expect(result.current.total).toBe(0);
    });
  });

  it('allows manual refetch', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    const { result } = renderHook(() => useAuditTrail('die-id-123'));

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledTimes(1);
    });

    // Manual refetch
    result.current.refetch?.();

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledTimes(2);
    });
  });
});
