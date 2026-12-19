import 'reflect-metadata';
import { NotFoundException } from '@nestjs/common';
import { GUARDS_METADATA, PATH_METADATA } from '@nestjs/common/constants';
import { AuthGuard } from '@nestjs/passport';
import { ROLES_KEY } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { ProductsController } from './products.controller';
import { ProductsService } from './products.service';

function makeQuery(result: any) {
  return {
    select: jest.fn().mockReturnThis(),
    sort: jest.fn().mockReturnThis(),
    skip: jest.fn().mockReturnThis(),
    limit: jest.fn().mockReturnThis(),
    populate: jest.fn().mockReturnThis(),
    lean: jest.fn().mockResolvedValue(result),
  };
}

describe('ProductsService moderation queue', () => {
  it('lists only PENDING_APPROVAL products with pagination and populated refs', async () => {
    const items = [{ _id: 'p1', name: 'Solar Inverter', status: 'PENDING_APPROVAL' }];
    const queryChain = makeQuery(items);
    const productsModel = {
      find: jest.fn().mockReturnValue(queryChain),
      countDocuments: jest.fn().mockResolvedValue(1),
    };
    const service = new ProductsService(productsModel as any, {} as any, {} as any);

    const result = await service.listPendingAdmin({ page: 2, limit: 10 });

    expect(productsModel.find).toHaveBeenCalledWith({ status: 'PENDING_APPROVAL' });
    expect(queryChain.sort).toHaveBeenCalledWith({ createdAt: -1, _id: -1 });
    expect(queryChain.skip).toHaveBeenCalledWith(10);
    expect(queryChain.limit).toHaveBeenCalledWith(10);
    expect(queryChain.populate).toHaveBeenCalledWith('categoryId', 'name slug');
    expect(queryChain.populate).toHaveBeenCalledWith(
      'sellerId',
      'businessName city verificationStatus',
    );
    expect(result).toEqual({
      items,
      pagination: { page: 2, limit: 10, total: 1, pages: 1 },
    });
  });

  it('clamps limit to 50 and applies escaped search, city, and category filters', async () => {
    const queryChain = makeQuery([]);
    const productsModel = {
      find: jest.fn().mockReturnValue(queryChain),
      countDocuments: jest.fn().mockResolvedValue(0),
    };
    const service = new ProductsService(productsModel as any, {} as any, {} as any);

    const result = await service.listPendingAdmin({
      categoryId: 'cat-1',
      city: 'Pune',
      search: 'Tata (Pro)',
      page: 0,
      limit: 500,
    });

    const filter = productsModel.find.mock.calls[0][0];
    expect(filter.status).toBe('PENDING_APPROVAL');
    expect(filter.categoryId).toBe('cat-1');
    expect(filter.city).toEqual(/^Pune$/i);
    expect(filter.$or).toHaveLength(3);
    expect(filter.$or[0].name).toEqual(/Tata \(Pro\)/i);
    expect(queryChain.skip).toHaveBeenCalledWith(0);
    expect(queryChain.limit).toHaveBeenCalledWith(50);
    expect(result.pagination).toEqual({ page: 1, limit: 50, total: 0, pages: 0 });
  });

  it('approves or rejects pending products and throws 404 when not pending', async () => {
    const productsModel = {
      findOneAndUpdate: jest
        .fn()
        .mockResolvedValueOnce({ _id: 'p1', status: 'ACTIVE' })
        .mockResolvedValueOnce({ _id: 'p2', status: 'REJECTED' })
        .mockResolvedValueOnce(null),
    };
    const service = new ProductsService(productsModel as any, {} as any, {} as any);

    await expect(service.review('p1', true)).resolves.toEqual({ _id: 'p1', status: 'ACTIVE' });
    await expect(service.review('p2', false)).resolves.toEqual({ _id: 'p2', status: 'REJECTED' });
    await expect(service.review('p3', true)).rejects.toBeInstanceOf(NotFoundException);

    expect(productsModel.findOneAndUpdate).toHaveBeenNthCalledWith(
      1,
      { _id: 'p1', status: 'PENDING_APPROVAL' },
      { $set: { status: 'ACTIVE' } },
      { new: true },
    );
    expect(productsModel.findOneAndUpdate).toHaveBeenNthCalledWith(
      2,
      { _id: 'p2', status: 'PENDING_APPROVAL' },
      { $set: { status: 'REJECTED' } },
      { new: true },
    );
  });
});

describe('ProductsController admin route protection', () => {
  it('exposes GET /products/admin guarded by JWT and ADMIN/SUPER_ADMIN roles', () => {
    const proto = ProductsController.prototype;
    const handler = proto.adminList;
    const path = Reflect.getMetadata(PATH_METADATA, handler);
    const roles = Reflect.getMetadata(ROLES_KEY, handler);
    const guards = Reflect.getMetadata(GUARDS_METADATA, handler);

    expect(path).toBe('admin');
    expect(roles).toEqual(['ADMIN', 'SUPER_ADMIN']);
    expect(guards).toEqual([AuthGuard('jwt'), RolesGuard]);
  });

  it('delegates adminList to products.listPendingAdmin', async () => {
    const listPendingAdmin = jest.fn().mockResolvedValue({ items: [], pagination: { page: 1, limit: 20, total: 0, pages: 0 } });
    const controller = new ProductsController({ listPendingAdmin } as any, {} as any);
    await controller.adminList({ page: 1, limit: 20, search: 'cement' });
    expect(listPendingAdmin).toHaveBeenCalledWith({ page: 1, limit: 20, search: 'cement' });
  });
});
