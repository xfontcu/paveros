import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import MaterialSelector from './MaterialSelector';
import * as materialService from '../../services/api';

jest.mock('../../services/api');

describe('MaterialSelector', () => {
  const mockSuppliers = [
    { id: '1', name: 'Supplier A' },
    { id: '2', name: 'Supplier B' },
  ];

  const mockMaterials = {
    '1': [
      { id: 'm1', name: 'Steel Grade 1', code: 'SG1' },
      { id: 'm2', name: 'Steel Grade 2', code: 'SG2' },
    ],
    '2': [
      { id: 'm3', name: 'Alloy A', code: 'AL1' },
    ],
  };

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders supplier dropdown without crash', async () => {
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });

    render(<MaterialSelector onChange={jest.fn()} />);

    await waitFor(() => {
      expect(screen.getByRole('combobox', { name: /supplier/i })).toBeInTheDocument();
    });
  });

  it('displays supplier options correctly', async () => {
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });

    const user = userEvent.setup();
    render(<MaterialSelector onChange={jest.fn()} />);

    const supplierSelect = screen.getByRole('combobox', { name: /supplier/i });
    await user.click(supplierSelect);

    await waitFor(() => {
      expect(screen.getByRole('option', { name: /Supplier A/i })).toBeInTheDocument();
      expect(screen.getByRole('option', { name: /Supplier B/i })).toBeInTheDocument();
    });
  });

  it('cascades to materials when supplier selected', async () => {
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });
    (materialService.getMaterialsBySupplier as jest.Mock).mockResolvedValue({
      data: mockMaterials['1'],
    });

    const user = userEvent.setup();
    render(<MaterialSelector onChange={jest.fn()} />);

    const supplierSelect = screen.getByRole('combobox', { name: /supplier/i });
    await user.selectOption(supplierSelect, '1');

    await waitFor(() => {
      expect(materialService.getMaterialsBySupplier).toHaveBeenCalledWith('1');
    });

    const materialSelect = screen.getByRole('combobox', { name: /material|grade/i });
    expect(materialSelect).not.toBeDisabled();
  });

  it('filters materials by search input', async () => {
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });
    (materialService.getMaterialsBySupplier as jest.Mock).mockResolvedValue({
      data: mockMaterials['1'],
    });

    const user = userEvent.setup();
    render(<MaterialSelector onChange={jest.fn()} />);

    // Select supplier first
    const supplierSelect = screen.getByRole('combobox', { name: /supplier/i });
    await user.selectOption(supplierSelect, '1');

    // Now filter materials
    const materialSearch = screen.getByPlaceholderText(/search materials/i);
    await user.type(materialSearch, 'Grade 2');

    await waitFor(() => {
      expect(screen.getByText(/SG2/i)).toBeInTheDocument();
      expect(screen.queryByText(/SG1/i)).not.toBeInTheDocument();
    });
  });

  it('shows fallback message when no materials available', async () => {
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });
    (materialService.getMaterialsBySupplier as jest.Mock).mockResolvedValue({
      data: [],
    });

    const user = userEvent.setup();
    render(<MaterialSelector onChange={jest.fn()} />);

    const supplierSelect = screen.getByRole('combobox', { name: /supplier/i });
    await user.selectOption(supplierSelect, '1');

    await waitFor(() => {
      expect(screen.getByText(/no materials available/i)).toBeInTheDocument();
    });
  });

  it('calls onChange callback when material selected', async () => {
    const onChangeMock = jest.fn();
    (materialService.getSuppliers as jest.Mock).mockResolvedValue({
      data: mockSuppliers,
    });
    (materialService.getMaterialsBySupplier as jest.Mock).mockResolvedValue({
      data: mockMaterials['1'],
    });

    const user = userEvent.setup();
    render(<MaterialSelector onChange={onChangeMock} />);

    const supplierSelect = screen.getByRole('combobox', { name: /supplier/i });
    await user.selectOption(supplierSelect, '1');

    await waitFor(() => {
      const materialSelect = screen.getByRole('combobox', { name: /material|grade/i });
      expect(materialSelect).not.toBeDisabled();
    });

    const materialSelect = screen.getByRole('combobox', { name: /material|grade/i });
    await user.selectOption(materialSelect, 'm1');

    expect(onChangeMock).toHaveBeenCalledWith(
      expect.objectContaining({ id: 'm1' })
    );
  });
});
