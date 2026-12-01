import { Injectable } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model, Types } from 'mongoose';
import { AdminAuditLog } from '../database/schemas/marketplace.schemas';

@Injectable()
export class AdminAuditService {
  constructor(
    @InjectModel(AdminAuditLog.name)
    private readonly logs: Model<AdminAuditLog>,
  ) {}

  async write(
    adminId: string,
    action: string,
    targetType: string,
    targetId: string,
    reason?: string,
  ) {
    return this.logs.create({
      adminId: new Types.ObjectId(adminId),
      action,
      targetType,
      targetId,
      ...(reason && { reason: reason.slice(0, 300) }),
    });
  }

  findNewest(skip: number, limit: number) {
    return this.logs.find().populate('adminId', 'fullName email').sort({ createdAt: -1, _id: -1 }).skip(skip).limit(limit).lean();
  }

  count() {
    return this.logs.countDocuments();
  }
}
