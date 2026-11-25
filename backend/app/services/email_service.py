import logging
import re
import smtplib
import ssl
from email.message import EmailMessage
from email.utils import formataddr

from app.core.config import settings

logger = logging.getLogger(__name__)


class EmailNotConfiguredError(RuntimeError):
    """Raised when SMTP credentials are not configured."""
    pass


class EmailAuthenticationError(RuntimeError):
    """Raised when SMTP authentication fails with Gmail / SMTP server."""
    pass


class EmailConnectionError(RuntimeError):
    """Raised when SMTP server connection fails or times out."""
    pass


class EmailRecipientRefusedError(RuntimeError):
    """Raised when the recipient email is rejected by the SMTP server."""
    pass


def mask_email(email: str) -> str:
    """Masks email for privacy, e.g. ramesh@example.com -> r****h@example.com."""
    try:
        parts = email.strip().split("@")
        if len(parts) != 2:
            return "***@***"
        local, domain = parts
        if len(local) <= 2:
            masked_local = f"{local[0]}***"
        else:
            masked_local = f"{local[0]}{'*' * (len(local) - 2)}{local[-1]}"
        return f"{masked_local}@{domain}"
    except Exception:
        return "***@***"


def send_password_reset_otp(
    recipient_email: str,
    otp: str,
    expiry_minutes: int = 5,
) -> dict:
    """
    Sends a password-reset OTP using Gmail SMTP or configured SMTP server.
    Includes both plain text and professional HTML email.
    Never logs credentials or the plaintext OTP.
    """
    host = settings.smtp_host.strip()
    port = settings.smtp_port
    username = settings.smtp_username.strip()
    password = settings.smtp_password.strip()
    from_email = settings.smtp_from_email.strip()
    from_name = settings.smtp_from_name.strip() or "GramSaksham"

    # Verify if credentials are configured
    if (
        not all([host, username, password, from_email])
        or username.startswith("your-")
        or password.startswith("your-")
    ):
        raise EmailNotConfiguredError(
            "SMTP email service is not configured. Please set SMTP_USERNAME and SMTP_PASSWORD in backend .env file."
        )

    recipient = recipient_email.strip().lower()
    masked_target = mask_email(recipient)

    message = EmailMessage()
    message["Subject"] = "GramSaksham - Password Reset OTP"
    message["From"] = formataddr((from_name, from_email))
    message["To"] = recipient

    # Plain text version
    text_content = f"""नमस्कार,

आपल्या ग्रामसक्षम (GramSaksham) खात्याचा पासवर्ड रीसेट करण्याची विनंती प्राप्त झाली आहे.

आपला OTP (One Time Password): {otp}

हा OTP पुढील {expiry_minutes} मिनिटांसाठी वैध आहे.
सुरक्षा सूचना: हा OTP कोणाशीही शेअर करू नका.

आपण पासवर्ड रीसेटची विनंती केली नसल्यास, कृपया या ईमेलकडे दुर्लक्ष करा.

आपला नम्र,
ग्रामसक्षम टीम
स्मार्ट ग्रामपंचायत प्रणाली, महाराष्ट्र शासन
"""
    message.set_content(text_content)

    # HTML version
    html_content = f"""<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <title>GramSaksham Password Reset OTP</title>
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #F4F8F5; margin: 0; padding: 24px;">
  <div style="max-width: 500px; margin: 0 auto; background-color: #ffffff; border-radius: 16px; padding: 32px; border: 1px solid #DCE8DF; box-shadow: 0 4px 12px rgba(0,0,0,0.05);">
    <div style="text-align: center; margin-bottom: 24px;">
      <h2 style="color: #075D35; margin: 0; font-size: 24px;">ग्रामसक्षम (GramSaksham)</h2>
      <p style="color: #666; font-size: 13px; margin: 4px 0 0 0;">स्मार्ट ग्रामपंचायत नागरिक सेवा</p>
    </div>
    <div style="border-top: 1px solid #EAEAEA; padding-top: 20px;">
      <p style="font-size: 15px; color: #2E3E33; margin-bottom: 12px;">नमस्कार,</p>
      <p style="font-size: 14px; color: #555; line-height: 1.5; margin-bottom: 20px;">
        आपल्या ग्रामसक्षम खात्याचा पासवर्ड रीसेट करण्यासाठी खालील 6-अंकी पडताळणी कोड (OTP) प्रविष्ट करा:
      </p>
      <div style="background-color: #EAF5EE; border-radius: 12px; padding: 18px; text-align: center; margin: 20px 0; border: 1.5px dashed #087A3E;">
        <span style="font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #087A3E; font-family: monospace;">{otp}</span>
      </div>
      <p style="font-size: 13px; color: #666; margin: 16px 0 8px 0;">
        ⏳ हा OTP पुढील <strong>{expiry_minutes} मिनिटांसाठी</strong> वैध आहे.
      </p>
      <p style="font-size: 12px; color: #D32F2F; margin: 12px 0 20px 0; background-color: #FFEBEE; padding: 8px 12px; border-radius: 8px;">
        ⚠️ <strong>सुरक्षा सूचना:</strong> हा कोड कोणाशीही शेअर करू नका. ग्रामपंचायत अधिकारी कधीही आपला OTP मागत नाहीत.
      </p>
      <p style="font-size: 12px; color: #888; line-height: 1.4;">
        आपण पासवर्ड रीसेटची विनंती केली नसल्यास, कृपया या संदेशाकडे दुर्लक्ष करा. आपले खाते सुरक्षित आहे.
      </p>
    </div>
    <div style="border-top: 1px solid #EAEAEA; margin-top: 24px; padding-top: 16px; text-align: center; font-size: 11px; color: #9E9E9E;">
      ग्रामसक्षम • डिजिटल ग्रामपंचायत उपक्रम • महाराष्ट्र शासन
    </div>
  </div>
</body>
</html>
"""
    message.add_alternative(html_content, subtype="html")

    try:
        context = ssl.create_default_context()

        with smtplib.SMTP(host, port, timeout=15) as server:
            server.ehlo()
            server.starttls(context=context)
            server.ehlo()
            server.login(username, password)
            server.send_message(message)

        logger.info("Password reset OTP email successfully delivered to %s", masked_target)
        return {"status": "sent", "channel": "email", "recipient": masked_target}

    except smtplib.SMTPAuthenticationError as auth_err:
        logger.error("SMTP authentication failed for user %s: %s", username, auth_err.smtp_error)
        raise EmailAuthenticationError(
            "SMTP authentication failed. Please verify your Gmail address and 16-character App Password."
        ) from auth_err

    except smtplib.SMTPRecipientsRefused as rec_err:
        logger.error("SMTP recipient rejected for %s: %s", masked_target, rec_err)
        raise EmailRecipientRefusedError(
            "The recipient email was rejected by the mail server."
        ) from rec_err

    except (smtplib.SMTPConnectError, smtplib.SMTPServerDisconnected, TimeoutError, OSError) as conn_err:
        logger.error("SMTP connection to %s:%s failed: %s", host, port, conn_err)
        raise EmailConnectionError(
            "Unable to connect to the email server. Please verify your network and SMTP host."
        ) from conn_err

    except smtplib.SMTPException as smtp_err:
        logger.error("SMTP error during OTP dispatch: %s", smtp_err)
        raise RuntimeError("Email delivery error occurred.") from smtp_err
