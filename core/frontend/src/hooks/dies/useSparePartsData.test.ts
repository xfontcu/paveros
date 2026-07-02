import { renderHook, waitFor } from '@testing-library/react';
import useSparePartsData from './useSparePartsData';
import * as dieService from '../../services/api';

jest.mock('../../services/api');
jest.useFakeTimers();

describe('useSparePartsData Hook', () => {
  const mockDies = [
    { id: '1', die_number: 'D001', description: 'Die 1' },
    { id: '2', die_number: 'D002', description: 'Die 2' },
  ];

  beforeEach(() => {
    jest.clearAllMocks();
    jest.clearAllTimers();
  });

  it('fetches dies list on mount', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.dies).toEqual(mockDies);
    });
  });

  it('sets loading state while fetching', async () => {
    (dieService.getDies as jest.Mock).mockImplementation(
      () => new Promise(() => {})
    );

    const { result } = renderHook(() => useSparePartsData());

    expect(result.current.loading).toBe(true);
  });

  it('sets error state on fetch failure', async () => {
    const error = new Error('Network error');
    (dieService.getDies as jest.Mock).mockRejectedValue(error);

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.error).toBeDefined();
      expect(result.current.loading).toBe(false);
    });
  });

  it('polls dies list every 30 seconds', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });

    renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(dieService.getDies).toHaveBeenCalledTimes(1);
    });

    // Fast-forward 30 seconds
    jest.advanceTimersByTime(30000);

    await waitFor(() => {
      expect(dieService.getDies).toHaveBeenCalledTimes(2);
    });

    // Fast-forward another 30 seconds
    jest.advanceTimersByTime(30000);

    await waitFor(() => {
      expect(dieService.getDies).toHaveBeenCalledTimes(3);
    });
  });

  it('creates die via POST request', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    (dieService.createDie as jest.Mock).mockResolvedValue({
      data: { id: '3', die_number: 'D003' },
    });

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.dies).toBeDefined();
    });

    const newDie = { die_number: 'D003', description: 'Die 3' };
    result.current.createDie(newDie);

    await waitFor(() => {
      expect(dieService.createDie).toHaveBeenCalledWith(newDie);
    });
  });

  it('updates die via PUT request', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    (dieService.updateDie as jest.Mock).mockResolvedValue({
      data: { id: '1', die_number: 'D001', description: 'Updated' },
    });

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.dies).toBeDefined();
    });

    const updatedDie = { id: '1', die_number: 'D001', description: 'Updated' };
    result.current.updateDie('1', updatedDie);

    await waitFor(() => {
      expect(dieService.updateDie).toHaveBeenCalledWith('1', updatedDie);
    });
  });

  it('performs optimistic update with rollback on error', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    (dieService.updateDie as jest.Mock).mockRejectedValue(
      new Error('Update failed')
    );

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.dies).toEqual(mockDies);
    });

    const updatedDie = { id: '1', die_number: 'D001-UPDATED' };

    // Optimistic update should show new value immediately
    result.current.updateDie('1', updatedDie);

    await waitFor(() => {
      const die = result.current.dies.find((d) => d.id === '1');
      expect(die?.die_number).toBe('D001-UPDATED');
    });

    // After error, should rollback
    await waitFor(() => {
      const die = result.current.dies.find((d) => d.id === '1');
      expect(die?.die_number).toBe('D001');
      expect(result.current.error).toBeDefined();
    });
  });

  it('retries with exponential backoff on failure', async () => {
    (dieService.getDies as jest.Mock)
      .mockRejectedValueOnce(new Error('Timeout'))
      .mockResolvedValueOnce({ data: mockDies });

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.error).toBeDefined();
    });

    // Fast-forward for retry (typically 1000ms initial backoff)
    jest.advanceTimersByTime(2000);

    await waitFor(() => {
      expect(dieService.getDies).toHaveBeenCalledTimes(2);
      expect(result.current.dies).toEqual(mockDies);
    });
  });

  it('handles RLS 403 error gracefully', async () => {
    (dieService.getDies as jest.Mock).mockRejectedValue({
      response: { status: 403, data: { message: 'Forbidden' } },
    });

    const { result } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.error).toBeDefined();
      expect(result.current.error?.status).toBe(403);
    });
  });

  it('clears error when refetch succeeds', async () => {
    (dieService.getDies as jest.Mock)
      .mockRejectedValueOnce(new Error('Network error'))
      .mockResolvedValueOnce({ data: mockDies });

    const { result, rerender } = renderHook(() => useSparePartsData());

    await waitFor(() => {
      expect(result.current.error).toBeDefined();
    });

    // Trigger manual refetch
    result.current.refetch?.();

    await waitFor(() => {
      expect(result.current.error).toBeNull();
      expect(result.current.dies).toEqual(mockDies);
    });
  });
});
