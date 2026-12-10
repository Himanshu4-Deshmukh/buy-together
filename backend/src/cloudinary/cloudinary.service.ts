import { Injectable, InternalServerErrorException } from '@nestjs/common';
import * as cloudinary from 'cloudinary';
import { Express } from 'express';
import * as streamifier from 'streamifier';

@Injectable()
export class CloudinaryService {
  constructor() {
    cloudinary.v2.config({
      cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
      api_key: process.env.CLOUDINARY_API_KEY,
      api_secret: process.env.CLOUDINARY_API_SECRET,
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

    const timestamp = Math.round(new Date().getTime() / 1000);
    const folderPath = folder;

    return new Promise((resolve, reject) => {
      console.log('=== CLOUDINARY UPLOAD DEBUG ===');
      console.log('file.buffer exists:', !!file?.buffer);
      console.log('file.buffer length:', file?.buffer?.length);
      console.log('file.mimetype:', file?.mimetype);
      console.log('file.size:', file?.size);
      const uploadStream = cloudinary.v2.uploader.upload_stream(
        {
          folder: folderPath,
          timestamp,
          resource_type: 'image',
          format: file.mimetype.split('/')[1],
          transformation: [
            { width: 2000, height: 2000, crop: 'limit' },
            { quality: 'auto' },
            { fetch_format: 'auto' },
          ],
        },
        (error: any, result: any) => {
          console.log('cloudinary upload result - error:', error);
          console.log('cloudinary upload result - result:', result);
          if (error) {
            reject(new InternalServerErrorException('Cloudinary upload failed'));
            return;
          }
          resolve({
            secure_url: result.secure_url,
            public_id: result.public_id,
          });
        },
      );
      console.log('about to pipe stream, buffer length:', file?.buffer?.length);
      streamifier.createReadStream(file.buffer).pipe(uploadStream);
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