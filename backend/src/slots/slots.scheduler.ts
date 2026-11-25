import { Injectable, Logger } from '@nestjs/common';
import { Cron, CronExpression } from '@nestjs/schedule';
import { SlotsService } from './slots.service';

@Injectable()
export class SlotsScheduler {
  private readonly logger = new Logger(SlotsScheduler.name);
  constructor(private readonly slots: SlotsService) {}

  @Cron(CronExpression.EVERY_MINUTE)
  async closeExpired() {
    try { await this.slots.closeExpiredSlots(); }
    catch (error) { this.logger.error('Failed to close expired slots', error instanceof Error ? error.stack : String(error)); }
  }

  @Cron('*/5 * * * *')
  async revealDueDiscounts() {
    try { await this.slots.revealDueBookingDiscounts(); }
    catch (error) { this.logger.error('Failed to reveal booking discounts', error instanceof Error ? error.stack : String(error)); }
  }
}
