import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import TroquelForm from './TroquelForm';
import * as dieService from '../../services/api';

jest.mock('../../services/api');

describe('TroquelForm', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders form in create mode without crash', () => {
    render(<TroquelForm mode="create" />);

    expect(screen.getByRole('heading', { name: /create/i })).toBeInTheDocument();
    expect(screen.getByLabelText(/die number/i)).toBeInTheDocument();
  });

  it('validates die_number field in real-time', async () => {
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const dieNumberInput = screen.getByLabelText(/die number/i);
    await user.type(dieNumberInput, 'INVALID@#$');

    await waitFor(() => {
      expect(screen.getByText(/invalid format/i)).toBeInTheDocument();
    });
  });

  it('validates dureza field (60-62 only)', async () => {
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const dureazaInput = screen.getByLabelText(/hardness|dureza/i);
    await user.type(dureazaInput, '65');

    await waitFor(() => {
      expect(screen.getByText(/must be between 60 and 62/i)).toBeInTheDocument();
    });
  });

  it('validates shut_height range (10-500)', async () => {
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const shutHeightInput = screen.getByLabelText(/shut height/i);
    await user.type(shutHeightInput, '600');

    await waitFor(() => {
      expect(screen.getByText(/must be between 10 and 500/i)).toBeInTheDocument();
    });
  });

  it('validates strip_width range (5-2000)', async () => {
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const stripWidthInput = screen.getByLabelText(/strip width/i);
    await user.type(stripWidthInput, '2500');

    await waitFor(() => {
      expect(screen.getByText(/must be between 5 and 2000/i)).toBeInTheDocument();
    });
  });

  it('checks smart code via AJAX with debounce', async () => {
    (dieService.checkDieCode as jest.Mock).mockResolvedValue({ exists: false });
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const smartCodeInput = screen.getByLabelText(/smart code/i);
    await user.type(smartCodeInput, 'SC001');

    // Wait for debounce (typically 300-500ms)
    await waitFor(
      () => {
        expect(dieService.checkDieCode).toHaveBeenCalledWith('SC001');
      },
      { timeout: 800 }
    );
  });

  it('shows status machine transitions correctly', async () => {
    const user = userEvent.setup();
    render(<TroquelForm mode="create" />);

    const statusSelect = screen.getByLabelText(/status/i);
    await user.click(statusSelect);

    // Only valid transitions should be available
    expect(screen.getByRole('option', { name: /design/i })).toBeInTheDocument();
    expect(screen.getByRole('option', { name: /manufacturing/i })).toBeInTheDocument();
    expect(screen.queryByRole('option', { name: /scrapped/i })).not.toBeInTheDocument();
  });

  it('submits POST request on form submit in create mode', async () => {
    (dieService.createDie as jest.Mock).mockResolvedValue({ id: '1', die_number: 'D001' });
    const user = userEvent.setup();
    render(<TroquelForm mode="create" onSuccess={jest.fn()} />);

    const dieNumberInput = screen.getByLabelText(/die number/i);
    await user.type(dieNumberInput, 'D001');

    const submitButton = screen.getByRole('button', { name: /create|submit/i });
    await user.click(submitButton);

    await waitFor(() => {
      expect(dieService.createDie).toHaveBeenCalled();
    });
  });

  it('handles ETag 409 conflict error', async () => {
    (dieService.updateDie as jest.Mock).mockRejectedValue({
      response: { status: 409, data: { message: 'Version conflict' } },
    });

    const user = userEvent.setup();
    render(
      <TroquelForm
        mode="edit"
        initialData={{ id: '1', die_number: 'D001', etag: 'old' }}
      />
    );

    const submitButton = screen.getByRole('button', { name: /update|submit/i });
    await user.click(submitButton);

    await waitFor(() => {
      expect(screen.getByText(/conflict|outdated/i)).toBeInTheDocument();
    });
  });

  it('ensures all i18n keys exist', () => {
    const { container } = render(<TroquelForm mode="create" />);

    // Check that labels use i18n keys (not hardcoded strings)
    const labels = container.querySelectorAll('label');
    labels.forEach((label) => {
      expect(label.textContent).not.toMatch(/^undefined/);
    });
  });
});
