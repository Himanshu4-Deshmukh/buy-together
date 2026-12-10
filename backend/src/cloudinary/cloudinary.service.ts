import { Injectable, InternalServerErrorException } from '@nestjs/common';
import * as cloudinary from 'cloudinary';
import { Express } from 'express';
import * as streamifier from 'streamifier';

@Injectable()
export class CloudinaryService {
  constructor() {
    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    const missing = [
      !cloudName && 'CLOUDINARY_CLOUD_NAME',
      !apiKey && 'CLOUDINARY_API_KEY',
      !apiSecret && 'CLOUDINARY_API_SECRET',
    ].filter(Boolean);
    if (missing.length > 0) {
      throw new Error(`Missing required Cloudinary environment variables: ${missing.join(', ')}`);
    }

    cloudinary.v2.config({
      cloud_name: cloudName,
      api_key: apiKey,
      api_secret: apiSecret,
    });
  }

  uploadImage(
    file: Express.Multer.File,
    folder: string,
  ): Promise<{ secure_url: string; public_id: string }> {
    const allowedTypes = ['image/jpeg', 'image/png', 'image/webp'];
    if (!allowedTypes.includes(file.mimetype)) {
      throw new Error('Invalid file type. Only JPG, PNG, WebP are allowed.');
    }
    if (file.size > 5 * 1024 * 1024) {
      throw new Error('File size must be under 5MB');
    }
    if (!Buffer.isBuffer(file.buffer) || file.buffer.length === 0) {
      throw new InternalServerErrorException('Uploaded image buffer is missing or empty');
    }

    return new Promise((resolve, reject) => {
      let settled = false;
      const fail = (error: unknown) => {
        if (settled) return;
        settled = true;
        const message = error instanceof Error ? error.message : String(error);
        reject(new InternalServerErrorException(`Cloudinary upload failed: ${message}`));
      };

      try {
        const uploadStream = cloudinary.v2.uploader.upload_stream(
          {
            folder,
            resource_type: 'image',
            format: file.mimetype.split('/')[1],
            transformation: [
              { width: 2000, height: 2000, crop: 'limit' },
              { quality: 'auto' },
              { fetch_format: 'auto' },
            ],
          },
          (error: any, result: any) => {
            if (error) {
              fail(error);
              return;
            }
            if (!result?.secure_url || !result?.public_id) {
              fail(new Error('Cloudinary returned no secure_url or public_id'));
              return;
            }
            if (settled) return;
            settled = true;
            resolve({ secure_url: result.secure_url, public_id: result.public_id });
          },
        );
        uploadStream.on('error', fail);
        const input = streamifier.createReadStream(file.buffer);
        input.on('error', fail);
        input.pipe(uploadStream);
      } catch (error) {
        fail(error);
      }
    });
  }

  deleteImage(publicId: string): Promise<void> {
    return new Promise((resolve, reject) => {
      cloudinary.v2.uploader.destroy(publicId, (error: any, _result: any) => {
        if (error) {
          reject(new InternalServerErrorException('Cloudinary deletion failed'));
          return;
        }
        resolve();
      });
    });
  }

  getImageUrl(publicId: string, options?: { width?: number; height?: number; crop?: string }): string {
    const baseUrl = cloudinary.v2.url(publicId, {
      secure: true,
      resource_type: 'image',
      ...(options ? { transformation: [{ width: options.width, height: options.height, crop: options.crop }] } : {}),
    });
    return baseUrl;
  }
}
