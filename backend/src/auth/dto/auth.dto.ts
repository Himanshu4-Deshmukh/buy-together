import { ApiProperty } from '@nestjs/swagger';
import { IsEmail, IsString, MaxLength, MinLength } from 'class-validator';

export class RegisterDto {
  @ApiProperty({ example: 'Aarav Sharma' }) @IsString() @MaxLength(100) fullName: string;
  @ApiProperty({ example: 'aarav@example.com' }) @IsEmail() email: string;
  @ApiProperty({ minLength: 8 }) @IsString() @MinLength(8) @MaxLength(72) password: string;
}
export class LoginDto {
  @ApiProperty({ example: 'aarav@example.com' }) @IsEmail() email: string;
  @ApiProperty() @IsString() @MinLength(8) @MaxLength(72) password: string;
}
export class RefreshDto {
  @ApiProperty() @IsString() @MinLength(20) refreshToken: string;
}
export class ForgotPasswordDto {
  @ApiProperty({ example: 'aarav@example.com' }) @IsEmail() email: string;
}
export class ResetPasswordDto {
  @ApiProperty({ description: 'One-time token sent by email' }) @IsString() @MinLength(32) token: string;
  @ApiProperty({ minLength: 8 }) @IsString() @MinLength(8) @MaxLength(72) password: string;
}
