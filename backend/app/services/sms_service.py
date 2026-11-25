import json
import logging
import re
import urllib.request
import urllib.error

from app.core.config import settings

logger = logging.getLogger(__name__)


class SMSNotConfiguredError(RuntimeError):
    """Raised when SMS provider credentials are not set."""
    pass


class InvalidPhoneNumberError(ValueError):
    """Raised when the given phone number is not a valid Indian mobile number."""
    pass


class SMSDeliveryError(RuntimeError):
    """Raised when the SMS provider fails to deliver the message."""
    pass


def validate_indian_phone_number(raw_phone: str) -> str:
    """
    Validates and normalizes an Indian 10-digit mobile number.
    Handles +91, 91 prefix, leading 0, and punctuation.
    """
    cleaned = re.sub(r"[\s\-\(\)\.]", "", str(raw_phone).strip())

    if cleaned.startswith("+91"):
        cleaned = cleaned[3:]
    elif cleaned.startswith("91") and len(cleaned) == 12:
        cleaned = cleaned[2:]
    elif cleaned.startswith("0") and len(cleaned) == 11:
        cleaned = cleaned[1:]

    if not re.match(r"^[6-9]\d{9}$", cleaned):
        raise InvalidPhoneNumberError(
            f"Invalid Indian mobile number: '{raw_phone}'. Must be a 10-digit number starting with 6, 7, 8, or 9."
        )

    return cleaned


def mask_phone_number(phone: str) -> str:
    """Masks phone number for privacy, e.g. 9876543210 -> ******3210."""
    try:
        clean = validate_indian_phone_number(phone)
        return f"******{clean[-4:]}"
    except Exception:
        return "******"


def send_sms_otp(
    phone_number: str,
    otp: str,
    expiry_minutes: int = 5,
) -> dict:
    """
    Sends a real SMS OTP to the registered Indian mobile number via configured SMS gateway.
    Supports Fast2SMS, 2Factor, and MSG91.
    Never logs the OTP or credentials.
    """
    api_key = settings.sms_api_key.strip()
    provider = settings.sms_provider.strip().lower()

    # Verify if credentials are configured
    if not api_key or api_key.startswith("your-") or provider in {"none", ""}:
        raise SMSNotConfiguredError(
            "SMS gateway is not configured on this server. Please configure SMS_API_KEY in the backend environment."
        )

    clean_phone = validate_indian_phone_number(phone_number)
    masked_phone = mask_phone_number(clean_phone)

    msg_text = (
        f"GramSaksham: Your password reset OTP is {otp}. "
        f"Valid for {expiry_minutes} minutes. Do not share this OTP with anyone."
    )

    try:
        if provider == "fast2sms":
            url = "https://www.fast2sms.com/dev/bulkV2"
            payload = json.dumps({
                "route": "q",
                "message": msg_text,
                "language": "english",
                "flash": 0,
                "numbers": clean_phone,
            }).encode("utf-8")

            req = urllib.request.Request(
                url,
                data=payload,
                headers={
                    "authorization": api_key,
                    "Content-Type": "application/json",
                    "User-Agent": "GramSaksham-SMS/1.0",
                },
                method="POST",
            )

            with urllib.request.urlopen(req, timeout=12) as response:
                resp_bytes = response.read()
                data = json.loads(resp_bytes.decode("utf-8"))

                if data.get("return") is True:
                    logger.info("SMS OTP successfully delivered to %s via Fast2SMS", masked_phone)
                    return {"status": "sent", "provider": "fast2sms", "recipient": masked_phone}
                else:
                    err_msg = data.get("message", "Unknown error from Fast2SMS")
                    logger.error("Fast2SMS delivery rejected: %s", err_msg)
                    raise SMSDeliveryError(f"Fast2SMS delivery error: {err_msg}")

        elif provider == "2factor":
            template = settings.sms_template_id or "GramSakshamOTP"
            url = f"https://2factor.in/API/V1/{api_key}/SMS/{clean_phone}/{otp}/{template}"

            req = urllib.request.Request(
                url,
                headers={"User-Agent": "GramSaksham-SMS/1.0"},
                method="GET",
            )

            with urllib.request.urlopen(req, timeout=12) as response:
                resp_bytes = response.read()
                data = json.loads(resp_bytes.decode("utf-8"))

                if data.get("Status") == "Success":
                    logger.info("SMS OTP successfully delivered to %s via 2Factor", masked_phone)
                    return {"status": "sent", "provider": "2factor", "recipient": masked_phone}
                else:
                    details = data.get("Details", "Failed to dispatch SMS")
                    logger.error("2Factor delivery rejected: %s", details)
                    raise SMSDeliveryError(f"2Factor delivery error: {details}")

        elif provider == "msg91":
            template_id = settings.sms_template_id
            if not template_id:
                raise SMSNotConfiguredError("MSG91 requires SMS_TEMPLATE_ID to be configured.")

            url = (
                f"https://control.msg91.com/api/v5/otp"
                f"?template_id={template_id}&mobile=91{clean_phone}&authkey={api_key}&otp={otp}"
            )

            req = urllib.request.Request(
                url,
                headers={"Content-Type": "application/json", "User-Agent": "GramSaksham-SMS/1.0"},
                method="POST",
            )

            with urllib.request.urlopen(req, timeout=12) as response:
                resp_bytes = response.read()
                data = json.loads(resp_bytes.decode("utf-8"))

                if data.get("type") == "success":
                    logger.info("SMS OTP successfully delivered to %s via MSG91", masked_phone)
                    return {"status": "sent", "provider": "msg91", "recipient": masked_phone}
                else:
                    msg = data.get("message", "MSG91 rejected delivery")
                    logger.error("MSG91 delivery rejected: %s", msg)
                    raise SMSDeliveryError(f"MSG91 delivery error: {msg}")

        else:
            raise SMSNotConfiguredError(
                f"Unsupported SMS provider '{provider}'. Supported: fast2sms, 2factor, msg91"
            )

    except urllib.error.HTTPError as http_err:
        try:
            err_body = http_err.read().decode("utf-8")
        except Exception:
            err_body = str(http_err)
        logger.error("SMS HTTP request failed with status %d: %s", http_err.code, err_body)
        raise SMSDeliveryError(f"SMS gateway returned HTTP error {http_err.code}") from http_err

    except urllib.error.URLError as url_err:
        logger.error("SMS connection failed: %s", url_err.reason)
        raise SMSDeliveryError("Failed to connect to SMS gateway. Check internet connection.") from url_err
