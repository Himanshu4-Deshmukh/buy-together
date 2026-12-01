import { BadRequestException } from '@nestjs/common';
import { extname } from 'path';

export const PROPERTY_IMAGE_MAX_BYTES = 5 * 1024 * 1024;
export const PROPERTY_IMAGE_TYPES: Record<string, string> = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

export function validatePropertyImage(file: { originalname: string; mimetype: string; size?: number }) {
  const extension = extname(file.originalname).toLowerCase();
  if (PROPERTY_IMAGE_TYPES[extension] !== file.mimetype) {
    throw new BadRequestException('Upload a JPG, PNG, or WebP image');
  }
  if (file.size != null && file.size > PROPERTY_IMAGE_MAX_BYTES) {
    throw new BadRequestException('Each photo must be 5 MB or smaller');
  }
}
