import { validate } from 'class-validator';
import { CreateSlotDto } from './slot.dto';

describe('CreateSlotDto product name validation', () => {
  it('rejects a one-word product name with the requested guidance', async () => {
    const dto = Object.assign(new CreateSlotDto(), { productName: 'Asus' });
    const errors = await validate(dto);
    const productName = errors.find((error) => error.property === 'productName');
    expect(productName?.constraints).toHaveProperty('matches', 'Please write brand and model, e.g. Asus TUF F15');
  });
});
