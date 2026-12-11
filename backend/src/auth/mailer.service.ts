import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';

@Injectable()
export class MailerService {
  private readonly logger = new Logger(MailerService.name);
  constructor(private config: ConfigService) {}
  async sendPasswordReset(email: string, token: string) {
    const host = this.config.get<string>('MAIL_HOST');
    const user = this.config.get<string>('MAIL_USER');
    const password = this.config.get<string>('MAIL_PASSWORD');
    const port = Number(this.config.get('MAIL_PORT', 587));
    if (!host || !user || !password) {
      if (this.config.get('APP_ENV') === 'development') return { developmentToken: token };
      this.logger.error('Password reset email is not configured');
      return {};
    }
    const transport = nodemailer.createTransport({ host, port, secure: port === 465, auth: { user, pass: password } });
    await transport.sendMail({
      from: this.config.get<string>('MAIL_FROM', user), to: email,
      subject: 'Reset your BuyTogether password',
      text: `Use this one-time password reset token within one hour:\n\n${token}\n\nIf you did not request a reset, ignore this message.`,
    });
    return {};
  }
}


