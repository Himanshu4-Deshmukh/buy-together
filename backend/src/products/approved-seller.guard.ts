import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import { ProductsService } from './products.service';
@Injectable()
export class ApprovedSellerGuard implements CanActivate {
  constructor(private products: ProductsService) {}
  async canActivate(context: ExecutionContext) {
    const request = context.switchToHttp().getRequest();
    await this.products.assertSellerCanUpload(request.user.userId);
    return true;
  }
}
