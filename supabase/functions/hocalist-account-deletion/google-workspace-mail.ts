import nodemailer from 'npm:nodemailer@10.6.2';
import { type DeletionEmail, SmtpRejectedError } from './email.ts';

export function googleWorkspaceSender(from: string, appPassword: string) {
  const transport = nodemailer.createTransport({
    host: 'smtp.gmail.com', port: 465, secure: true,
    auth: {user: from, pass: appPassword},
    tls: {minVersion: 'TLSv1.2'},
    connectionTimeout: 5000, greetingTimeout: 5000, socketTimeout: 10000,
  });
  return async (message: DeletionEmail) => {
    try {
      const result = await transport.sendMail({
        from: {name: 'Hocalist Support', address: from}, to: [{name: '', address: message.to}],
        subject: message.subject, text: message.text,
        messageId: `<${message.key}@hocalist.com>`,
      });
      if (result.accepted.length !== 1) throw new Error('delivery_not_confirmed');
    } catch (error) {
      // A temporary negative reply confirms the server did not accept this email.
      // A dropped connection can occur after acceptance and must not trigger a resend.
      const response = (error as {responseCode?: number})?.responseCode;
      if (typeof response === 'number' && response >= 400 && response < 500) {
        throw new SmtpRejectedError('google_smtp_temporary_rejection');
      }
      throw new Error('google_smtp_delivery_not_confirmed');
    }
  };
}
