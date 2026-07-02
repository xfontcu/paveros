import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import AuditTrailViewer from './AuditTrailViewer';
import * as auditService from '../../services/api';

jest.mock('../../services/api');

describe('AuditTrailViewer', () => {
  const mockAuditTrail = {
    items: [
      {
        id: '1',
        action: 'create',
        user: 'user@example.com',
        timestamp: '2026-01-01T10:00:00Z',
        details: { die_number: 'D001' },
        before: null,
        after: { die_number: 'D001', description: 'Test' },
      },
      {
        id: '2',
        action: 'update',
        user: 'user@example.com',
        timestamp: '2026-01-02T11:00:00Z',
        details: { field: 'description' },
        before: { description: 'Old' },
        after: { description: 'New' },
      },
    ],
    total: 2,
    page: 1,
    per_page: 50,
  };

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders timeline without crash', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByRole('heading')).toBeInTheDocument();
    });
  });

  it('displays audit events on timeline', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/create/i)).toBeInTheDocument();
      expect(screen.getByText(/update/i)).toBeInTheDocument();
    });
  });

  it('filters by action type buttons', async () => {
    (auditService.getAuditTrail as jest.Mock)
      .mockResolvedValueOnce(mockAuditTrail)
      .mockResolvedValueOnce({
        ...mockAuditTrail,
        items: [mockAuditTrail.items[0]],
        total: 1,
      });

    const user = userEvent.setup();
    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/create/i)).toBeInTheDocument();
    });

    // Click create filter button
    const createButton = screen.getByRole('button', { name: /create/i });
    await user.click(createButton);

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledWith(
        '1',
        expect.objectContaining({ action: 'create' })
      );
    });
  });

  it('expands details with JSON diff view', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    const user = userEvent.setup();
    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/update/i)).toBeInTheDocument();
    });

    const expandButtons = screen.getAllByRole('button', { name: /expand|details/i });
    await user.click(expandButtons[0]);

    await waitFor(() => {
      expect(screen.getByText(/before|after/i)).toBeInTheDocument();
    });
  });

  it('displays user and timestamp for each event', async () => {
    (auditService.getAuditTrail as jest.Mock).mockResolvedValue(mockAuditTrail);

    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/user@example.com/)).toBeInTheDocument();
      expect(screen.getByText(/2026-01-01|2026-01-02/)).toBeInTheDocument();
    });
  });

  it('handles 403 unauthorized error', async () => {
    (auditService.getAuditTrail as jest.Mock).mockRejectedValue({
      response: { status: 403, data: { message: 'Forbidden' } },
    });

    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/access denied|forbidden/i)).toBeInTheDocument();
    });
  });

  it('paginates audit trail with 50 items per page', async () => {
    const largeMockTrail = {
      ...mockAuditTrail,
      items: Array.from({ length: 50 }, (_, i) => ({
        id: String(i),
        action: 'update',
        user: 'user@example.com',
        timestamp: `2026-01-${String(i + 1).padStart(2, '0')}T10:00:00Z`,
        details: {},
        before: {},
        after: {},
      })),
      total: 100,
    };

    (auditService.getAuditTrail as jest.Mock)
      .mockResolvedValueOnce(largeMockTrail)
      .mockResolvedValueOnce({
        ...largeMockTrail,
        items: Array.from({ length: 50 }, (_, i) => ({
          id: String(i + 50),
          action: 'update',
          user: 'user@example.com',
          timestamp: `2026-02-${String(i + 1).padStart(2, '0')}T10:00:00Z`,
          details: {},
          before: {},
          after: {},
        })),
        page: 2,
      });

    const user = userEvent.setup();
    render(<AuditTrailViewer dieId="1" />);

    await waitFor(() => {
      expect(screen.getByText(/2026-01-01/)).toBeInTheDocument();
    });

    // Navigate to page 2
    const nextButton = screen.getByRole('button', { name: /next|>/ });
    await user.click(nextButton);

    await waitFor(() => {
      expect(auditService.getAuditTrail).toHaveBeenCalledWith(
        '1',
        expect.objectContaining({ page: 2 })
      );
    });
  });
});
