// Gmail SMTP sender. MAIL_TRANSPORT=json logs messages instead of sending (local testing).
import nodemailer from 'nodemailer';

let transport;

function getTransport() {
  if (process.env.MAIL_TRANSPORT === 'json') {
    transport ??= nodemailer.createTransport({ jsonTransport: true });
    return transport;
  }
  if (!process.env.GMAIL_USER || !process.env.GMAIL_APP_PASSWORD) {
    throw new Error('GMAIL_USER / GMAIL_APP_PASSWORD are not set');
  }
  transport ??= nodemailer.createTransport({
    host: 'smtp.gmail.com',
    port: 465,
    secure: true,
    auth: { user: process.env.GMAIL_USER, pass: process.env.GMAIL_APP_PASSWORD },
  });
  return transport;
}

const from = () => `"Pantry" <${process.env.GMAIL_USER}>`;

export const gmailMailer = {
  async sendCode(email, code) {
    await getTransport().sendMail({
      from: from(),
      to: email,
      subject: `Your Pantry code: ${code}`,
      text:
        `Your Pantry sign-in code is ${code}. It expires in 10 minutes.\n` +
        `If you didn't ask for it, ignore this email.\n`,
    });
  },
  async sendAlert(text) {
    await getTransport().sendMail({
      from: from(),
      to: process.env.GMAIL_USER,
      subject: 'Pantry sign-in alert',
      text,
    });
  },
};
