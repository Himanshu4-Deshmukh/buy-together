import { Types } from 'mongoose';
import { CloudinaryService } from '../cloudinary/cloudinary.service';
import { AdminAuditService } from '../admin/admin-audit.service';
import { AdminPropertiesController } from './properties.controller';
import { PropertiesService } from './properties.service';

describe('property image upload flow', () => {
  const propertyId = new Types.ObjectId().toString();
  const buffer = Buffer.from('test-image-bytes');
  const file = {
    buffer,
    size: buffer.length,
    mimetype: 'image/jpeg',
    originalname: 'house.jpg',
  } as Express.Multer.File;

  function setup(cloudinaryUpload: jest.Mock) {
    const savedProperty = {
      _id: propertyId,
      images: ['https://res.cloudinary.com/demo/image/upload/v1/house.jpg'],
      publicIds: ['buy-together/properties/house'],
    };
    const lean = jest.fn().mockResolvedValue(savedProperty);
    const select = jest.fn().mockReturnValue({ lean });
    const findOneAndUpdate = jest.fn().mockReturnValue({ select });
    const model = { findOneAndUpdate, exists: jest.fn() };
    const cloudinary = { uploadImage: cloudinaryUpload } as unknown as CloudinaryService;
    const properties = new PropertiesService(
      model as any,
      { write: jest.fn() } as unknown as AdminAuditService,
      cloudinary,
    );
    const controller = new AdminPropertiesController(properties, cloudinary);
    return { controller, findOneAndUpdate };
  }

  it('passes the memory buffer to Cloudinary and saves its URL and public ID', async () => {
    const cloudinaryUpload = jest.fn().mockResolvedValue({
      secure_url: 'https://res.cloudinary.com/demo/image/upload/v1/house.jpg',
      public_id: 'buy-together/properties/house',
    });
    const { controller, findOneAndUpdate } = setup(cloudinaryUpload);

    const response = await controller.uploadImage(propertyId, { headers: {} }, file);

    expect(cloudinaryUpload).toHaveBeenCalledWith(file, 'buy-together/properties');
    expect(cloudinaryUpload.mock.calls[0][0].buffer).toBe(buffer);
    expect(findOneAndUpdate).toHaveBeenCalledWith(
      expect.objectContaining({ _id: expect.any(Types.ObjectId) }),
      {
        $push: {
          images: 'https://res.cloudinary.com/demo/image/upload/v1/house.jpg',
          publicIds: 'buy-together/properties/house',
        },
      },
      { new: true, runValidators: true },
    );
    expect(response.images).toContain('https://res.cloudinary.com/demo/image/upload/v1/house.jpg');
    expect(response.publicIds).toContain('buy-together/properties/house');
  });

  it('does not update MongoDB or save a local path when Cloudinary fails', async () => {
    const cloudinaryUpload = jest.fn().mockRejectedValue(new Error('Cloudinary unavailable'));
    const { controller, findOneAndUpdate } = setup(cloudinaryUpload);

    await expect(controller.uploadImage(propertyId, { headers: {} }, file))
      .rejects.toThrow('Property image upload failed');

    expect(findOneAndUpdate).not.toHaveBeenCalled();
  });
});
