import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { AuthModule } from '../auth/auth.module';
import { User, UserSchema } from '../database/schemas/marketplace.schemas';
import { WorkflowGateway } from './workflow.gateway';
import { WorkflowRealtimeService } from './workflow-realtime.service';

@Module({
  imports: [
    AuthModule,
    MongooseModule.forFeature([{ name: User.name, schema: UserSchema }]),
  ],
  providers: [WorkflowGateway, WorkflowRealtimeService],
  exports: [WorkflowRealtimeService],
})
export class RealtimeModule {}
