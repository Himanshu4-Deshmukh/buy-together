import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Notification } from '../database/schemas/marketplace.schemas';
@Injectable()
export class NotificationsService {
  constructor(@InjectModel(Notification.name) private notifications: Model<Notification>) {}
  async list(userId: string, page = 1, limit = 20) { page = Math.max(1, Number(page) || 1); limit = Math.min(50, Math.max(1, Number(limit) || 20)); const filter = { userId }; const [items, total, unread] = await Promise.all([this.notifications.find(filter).sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit).lean(), this.notifications.countDocuments(filter), this.notifications.countDocuments({ ...filter, isRead: false })]); return { items, unread, pagination: { page, limit, total, pages: Math.ceil(total / limit) } }; }
  async markRead(userId: string, id: string) { const item = await this.notifications.findOneAndUpdate({ _id: id, userId }, { $set: { isRead: true } }, { new: true }); if (!item) throw new NotFoundException('Notification not found'); return item; }
  async markAllRead(userId: string) { const result = await this.notifications.updateMany({ userId, isRead: false }, { $set: { isRead: true } }); return { updated: result.modifiedCount }; }
}
