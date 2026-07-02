import { renderHook, act, waitFor } from '@testing-library/react';
import useDieForm from './useDieForm';
import * as dieService from '../../services/api';

jest.mock('../../services/api');

describe('useDieForm Hook', () => {
  const initialData = {
    die_number: 'D001',
    description: 'Test Die',
    dureza: '61',
    shut_height: '250',
    strip_width: '1000',
  };

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('initializes form state correctly', () => {
    const { result } = renderHook(() => useDieForm('create', initialData));

    expect(result.current.values).toEqual(initialData);
    expect(result.current.errors).toEqual({});
    expect(result.current.touched).toEqual({});
  });

  it('updates field value on change', () => {
    const { result } = renderHook(() => useDieForm('create'));

    act(() => {
      result.current.handleChange({
        target: { name: 'die_number', value: 'D002' },
      } as any);
    });

    expect(result.current.values.die_number).toBe('D002');
  });

  it('validates field on blur', () => {
    const { result } = renderHook(() => useDieForm('create'));

    act(() => {
      result.current.handleBlur({
        target: { name: 'dureza' },
      } as any);
    });

    expect(result.current.touched.dureza).toBe(true);

    // Set invalid value
    act(() => {
      result.current.handleChange({
        target: { name: 'dureza', value: '65' },
      } as any);
    });

    act(() => {
      result.current.handleBlur({
        target: { name: 'dureza' },
      } as any);
    });

    expect(result.current.errors.dureza).toBeDefined();
  });

  it('validates entire form', () => {
    const { result } = renderHook(() => useDieForm('create'));

    act(() => {
      result.current.setValues({
        die_number: 'INVALID@',
        description: '',
        dureza: '70',
      });
    });

    const isValid = result.current.validate();

    expect(isValid).toBe(false);
    expect(Object.keys(result.current.errors).length).toBeGreaterThan(0);
  });

  it('provides state machine transition validation', () => {
    const { result } = renderHook(() => useDieForm('edit', {
      ...initialData,
      status: 'active',
    }));

    // Active -> maintenance should be allowed
    const canTransitionToMaintenance = result.current.canTransitionTo('maintenance');
    expect(canTransitionToMaintenance).toBe(true);

    // Active -> scrapped should be allowed
    const canTransitionToScrapped = result.current.canTransitionTo('scrapped');
    expect(canTransitionToScrapped).toBe(true);

    // active -> design should not be allowed
    const canTransitionToDesign = result.current.canTransitionTo('design');
    expect(canTransitionToDesign).toBe(false);
  });

  it('submits POST request in create mode', async () => {
    (dieService.createDie as jest.Mock).mockResolvedValue({
      data: { id: '1', ...initialData },
    });

    const onSuccess = jest.fn();
    const { result } = renderHook(() => useDieForm('create', initialData, { onSuccess }));

    await act(async () => {
      await result.current.submit();
    });

    expect(dieService.createDie).toHaveBeenCalledWith(initialData);
    expect(onSuccess).toHaveBeenCalled();
  });

  it('submits PUT request in edit mode', async () => {
    (dieService.updateDie as jest.Mock).mockResolvedValue({
      data: { id: '1', ...initialData },
    });

    const onSuccess = jest.fn();
    const { result } = renderHook(() =>
      useDieForm('edit', { id: '1', ...initialData }, { onSuccess })
    );

    await act(async () => {
      await result.current.submit();
    });

    expect(dieService.updateDie).toHaveBeenCalledWith('1', expect.any(Object));
    expect(onSuccess).toHaveBeenCalled();
  });

  it('prevents submit if validation fails', async () => {
    const { result } = renderHook(() => useDieForm('create'));

    act(() => {
      result.current.setValues({
        die_number: 'INVALID@',
        description: '',
      });
    });

    await act(async () => {
      await result.current.submit();
    });

    expect(dieService.createDie).not.toHaveBeenCalled();
  });

  it('sets form state to submitting during submit', async () => {
    (dieService.createDie as jest.Mock).mockImplementation(
      () => new Promise((resolve) => setTimeout(() => resolve({ data: initialData }), 100))
    );

    const { result } = renderHook(() => useDieForm('create', initialData));

    const submitPromise = act(async () => {
      await result.current.submit();
    });

    expect(result.current.submitting).toBe(true);

    await submitPromise;

    expect(result.current.submitting).toBe(false);
  });

  it('handles submit error and displays message', async () => {
    const errorMessage = 'Validation error';
    (dieService.createDie as jest.Mock).mockRejectedValue(
      new Error(errorMessage)
    );

    const { result } = renderHook(() => useDieForm('create', initialData));

    await act(async () => {
      await result.current.submit();
    });

    expect(result.current.submitError).toBeDefined();
  });

  it('resets form to initial state', () => {
    const { result } = renderHook(() => useDieForm('create', initialData));

    act(() => {
      result.current.setValues({
        ...initialData,
        die_number: 'D999',
      });
    });

    expect(result.current.values.die_number).toBe('D999');

    act(() => {
      result.current.reset();
    });

    expect(result.current.values).toEqual(initialData);
    expect(result.current.errors).toEqual({});
    expect(result.current.touched).toEqual({});
  });

  it('marks field as dirty when modified', () => {
    const { result } = renderHook(() => useDieForm('create', initialData));

    expect(result.current.dirty).toBe(false);

    act(() => {
      result.current.handleChange({
        target: { name: 'die_number', value: 'D002' },
      } as any);
    });

    expect(result.current.dirty).toBe(true);
  });
});
