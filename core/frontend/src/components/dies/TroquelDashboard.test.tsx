import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import TroquelDashboard from './TroquelDashboard';
import * as dieService from '../../services/api';

jest.mock('../../services/api');

describe('TroquelDashboard', () => {
  const mockDies = [
    {
      id: '1',
      die_number: 'D001',
      description: 'Test Die 1',
      status: 'active',
      last_maintenance: '2026-01-01',
      total_cost: 5000,
    },
    {
      id: '2',
      die_number: 'D002',
      description: 'Test Die 2',
      status: 'maintenance',
      last_maintenance: '2026-01-02',
      total_cost: 3000,
    },
  ];

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders without crash', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByRole('heading')).toBeInTheDocument();
    });
  });

  it('displays KPI cards with correct values', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByText(/active/i)).toBeInTheDocument();
      expect(screen.getByText(/maintenance/i)).toBeInTheDocument();
    });
  });

  it('filters table by search input', async () => {
    (dieService.getDies as jest.Mock).mockResolvedValue({ data: mockDies });
    const user = userEvent.setup();
    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByText('D001')).toBeInTheDocument();
    });

    const searchInput = screen.getByPlaceholderText(/search/i);
    await user.type(searchInput, 'D002');

    await waitFor(() => {
      expect(screen.queryByText('D001')).not.toBeInTheDocument();
      expect(screen.getByText('D002')).toBeInTheDocument();
    });
  });

  it('paginates table with 10 rows per page', async () => {
    const largeDiesList = Array.from({ length: 25 }, (_, i) => ({
      id: String(i),
      die_number: `D${String(i).padStart(3, '0')}`,
      description: `Die ${i}`,
      status: 'active',
      last_maintenance: '2026-01-01',
      total_cost: 5000,
    }));

    (dieService.getDies as jest.Mock).mockResolvedValue({ data: largeDiesList });
    const user = userEvent.setup();
    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByText('D000')).toBeInTheDocument();
    });

    // Verify page 1 shows 10 items
    const rows = screen.getAllByRole('row');
    expect(rows.length).toBeLessThanOrEqual(11); // header + 10 data rows

    // Click next page
    const nextButton = screen.getByRole('button', { name: /next/i });
    await user.click(nextButton);

    await waitFor(() => {
      expect(screen.getByText('D010')).toBeInTheDocument();
    });
  });

  it('handles RLS 403 error gracefully', async () => {
    (dieService.getDies as jest.Mock).mockRejectedValue({
      response: { status: 403, data: { message: 'Forbidden' } },
    });

    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByText(/access denied|forbidden/i)).toBeInTheDocument();
    });
  });

  it('displays loading state while fetching data', async () => {
    (dieService.getDies as jest.Mock).mockImplementation(
      () => new Promise(() => {})
    );
    render(<TroquelDashboard />);

    expect(screen.getByText(/loading/i)).toBeInTheDocument();
  });

  it('displays error state when data fetch fails', async () => {
    (dieService.getDies as jest.Mock).mockRejectedValue(new Error('Network error'));
    render(<TroquelDashboard />);

    await waitFor(() => {
      expect(screen.getByText(/error/i)).toBeInTheDocument();
    });
  });
});
