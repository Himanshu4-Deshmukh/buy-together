import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { MongooseModule } from '@nestjs/mongoose';
import { AuthModule } from './auth/auth.module';
import { UsersModule } from './users/users.module';
import { CategoriesModule } from './categories/categories.module';
import { ProductsModule } from './products/products.module';
import { SellersModule } from './sellers/sellers.module';
import { CampaignsModule } from './campaigns/campaigns.module';
import { GroupRequestsModule } from './group-requests/group-requests.module';
import { OrdersModule } from './orders/orders.module';
import { AdminModule } from './admin/admin.module';
import { NotificationsModule } from './notifications/notifications.module';
import { AddressesModule } from './addresses/addresses.module';
import { ReviewsModule } from './reviews/reviews.module';
import { APP_GUARD } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, envFilePath: ['.env', 'backend/.env'] }),
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 100 }]),
    // Keep Mongo indexes enabled for this MVP so unique membership and order
    // constraints are guaranteed on first boot in every environment.
    MongooseModule.forRootAsync({ imports: [ConfigModule], inject: [ConfigService], useFactory: (config: ConfigService) => ({ uri: config.getOrThrow<string>('MONGODB_URI'), autoIndex: true }) }),
    AuthModule,
    UsersModule,
    CategoriesModule,
    ProductsModule,
    SellersModule,
    CampaignsModule,
    GroupRequestsModule,
    OrdersModule,
    AdminModule,
    NotificationsModule,
    AddressesModule,
    ReviewsModule,
  ],
  providers: [{ provide: APP_GUARD, useClass: ThrottlerGuard }],
})
export class AppModule {}
