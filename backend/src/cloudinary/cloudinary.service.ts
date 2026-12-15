import { BadRequestException, Injectable, InternalServerErrorException } from '@nestjs/common';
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

  uploadDocument(
    file: Express.Multer.File,
    folder: string,
  ): Promise<{ public_id: string; format: string }> {
    const allowedTypes = ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'];
    if (!allowedTypes.includes(file.mimetype)) {
      throw new Error('Only PDF, JPG, PNG, and WebP documents are allowed.');
    }
    if (file.size > 8 * 1024 * 1024) {
      throw new Error('Document files must be smaller than 8 MB.');
    }
    if (!Buffer.isBuffer(file.buffer) || file.buffer.length === 0) {
      throw new InternalServerErrorException('Uploaded document buffer is missing or empty');
    }
    const bytes = file.buffer;
    const matchesMime = file.mimetype === 'application/pdf'
      ? bytes.subarray(0, 5).toString('ascii') === '%PDF-'
      : file.mimetype === 'image/jpeg'
        ? bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff
        : file.mimetype === 'image/png'
          ? bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))
          : bytes.subarray(0, 4).toString('ascii') === 'RIFF' &&
            bytes.subarray(8, 12).toString('ascii') === 'WEBP';
    if (!matchesMime) {
      throw new BadRequestException('The selected file does not match its document type.');
    }

    return new Promise((resolve, reject) => {
      const fail = (error: unknown) => {
        const message = error instanceof Error ? error.message : String(error);
        reject(new InternalServerErrorException(`Document upload failed: ${message}`));
      };
      try {
        const uploadStream = cloudinary.v2.uploader.upload_stream(
          {
            folder,
            resource_type: 'raw',
            type: 'authenticated',
            use_filename: false,
            unique_filename: true,
          },
          (error: any, result: any) => {
            if (error || !result?.public_id) {
              fail(error ?? new Error('Cloudinary returned no document ID'));
              return;
            }
            resolve({ public_id: result.public_id, format: result.format ?? '' });
          },
        );
        uploadStream.on('error', fail);
        streamifier.createReadStream(file.buffer).pipe(uploadStream);
      } catch (error) {
        fail(error);
      }
    });
  }

  deleteDocument(publicId: string): Promise<void> {
    return new Promise((resolve, reject) => {
      cloudinary.v2.uploader.destroy(
        publicId,
        { resource_type: 'raw', type: 'authenticated' },
        (error: any, result: any) => {
          if (error || result?.result !== 'ok') {
            reject(new InternalServerErrorException('Could not clean up the uploaded document'));
            return;
          }
          resolve();
        },
      );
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
