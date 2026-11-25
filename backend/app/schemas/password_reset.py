from pydantic import BaseModel, Field, field_validator


class ForgotPasswordRequest(BaseModel):
    email: str = Field(description="Registered email address or 10-digit mobile number")
    channel: str = Field(default="auto", description="Preferred delivery channel: 'email', 'sms', or 'auto'")

    @field_validator("email")
    @classmethod
    def validate_identifier(cls, value: str) -> str:
        val = value.strip()
        if not val:
            raise ValueError("Email or mobile number is required")
        return val


class ForgotPasswordResponse(BaseModel):
    message: str
    channel: str = "email"
    recipient_masked: str | None = None
    delivery_status: str = "delivered"


class VerifyOtpRequest(BaseModel):
    email: str
    otp: str = Field(pattern=r"^[0-9]{6}$")

    @field_validator("email")
    @classmethod
    def normalize_identifier(cls, value: str) -> str:
        return value.strip().lower()

    @field_validator("otp")
    @classmethod
    def normalize_otp(cls, value: str) -> str:
        return value.strip()


class VerifyOtpResponse(BaseModel):
    valid: bool
    message: str


class ResetPasswordRequest(BaseModel):
    email: str
    otp: str = Field(pattern=r"^[0-9]{6}$")
    new_password: str = Field(min_length=8, max_length=128)

    @field_validator("email")
    @classmethod
    def normalize_identifier(cls, value: str) -> str:
        return value.strip().lower()

    @field_validator("otp")
    @classmethod
    def normalize_otp(cls, value: str) -> str:
        return value.strip()
