import { BadRequestException } from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { PropertyStatus } from '../database/schemas/marketplace.schemas';
import { CreatePropertyDto } from './dto/property.dto';
import { PropertiesService } from './properties.service';
import { PROPERTY_IMAGE_MAX_BYTES, validatePropertyImage } from './property-upload';

describe('PropertiesService', () => {
  it('only queries published properties for the public list', async () => {
    const query = {
      select: jest.fn().mockReturnThis(),
      sort: jest.fn().mockReturnThis(),
      skip: jest.fn().mockReturnThis(),
      limit: jest.fn().mockReturnThis(),
      lean: jest.fn().mockResolvedValue([{ status: PropertyStatus.PUBLISHED }]),
    };
    const model = {
      find: jest.fn().mockReturnValue(query),
      countDocuments: jest.fn().mockResolvedValue(1),
    };
    const service = new PropertiesService(model as any, { write: jest.fn() } as any, { uploadImage: jest.fn() } as any);

    const page = await service.listPublic({} as any);

    expect(model.find).toHaveBeenCalledWith({ status: PropertyStatus.PUBLISHED });
    expect(page.items).toEqual([{ status: PropertyStatus.PUBLISHED }]);
  });

  it('rejects plot listings with bedrooms', async () => {
    const service = new PropertiesService({} as any, { write: jest.fn() } as any, { uploadImage: jest.fn() } as any);
    await expect(service.create({ type: 'PLOT', bedrooms: 2 } as any, 'user-id'))
      .rejects.toThrow('Bedrooms can only be set for flat listings');
  });

  it('rejects price fields and validates area, image paths, and unknown fields', async () => {
    const dto = plainToInstance(CreatePropertyDto, {
      type: 'FLAT', title: 'Demo flat', locality: 'Dharampeth', city: 'Nagpur',
      priceInr: 0, areaSqFt: 10000001, bedrooms: 2,
      description: 'A sufficiently long property description.',
      images: ['https://example.test/photo.jpg'], unexpected: true,
    });
    const errors = await validate(dto, { whitelist: true, forbidNonWhitelisted: true });
    const fields = errors.map((error) => error.property);
    expect(fields).toEqual(expect.arrayContaining(['priceInr', 'areaSqFt', 'images', 'unexpected']));
  });

  it('rejects image extensions and MIME types that do not match', () => {
    expect(() => validatePropertyImage({ originalname: 'photo.gif', mimetype: 'image/gif' }))
      .toThrow(BadRequestException);
    expect(() => validatePropertyImage({ originalname: 'photo.jpg', mimetype: 'image/png' }))
      .toThrow(BadRequestException);
  });

  it('rejects photos larger than 5 MB', () => {
    expect(PROPERTY_IMAGE_MAX_BYTES).toBe(5 * 1024 * 1024);
    expect(() => validatePropertyImage({ originalname: 'photo.jpg', mimetype: 'image/jpeg', size: PROPERTY_IMAGE_MAX_BYTES + 1 }))
      .toThrow('Each photo must be 5 MB or smaller');
  });
});
