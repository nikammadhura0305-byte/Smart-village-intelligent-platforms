import re
from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator, model_validator


class VillageCreate(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    district: str = Field(min_length=2, max_length=100)
    state: str = Field(default="Maharashtra", min_length=2, max_length=100)


class RegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    phone_number: str = Field(pattern=r"^[6-9][0-9]{9}$")
    password: str = Field(min_length=8, max_length=128)
    village: VillageCreate

    @field_validator("full_name")
    @classmethod
    def validate_full_name(cls, v: str) -> str:
        s = v.strip()
        if len(s) < 2:
            raise ValueError("Full name must contain at least 2 characters")
        return s

    @field_validator("phone_number")
    @classmethod
    def validate_phone_number(cls, v: str) -> str:
        s = v.strip()
        if not re.match(r"^[6-9][0-9]{9}$", s):
            raise ValueError("Mobile number must contain exactly 10 digits and start with 6, 7, 8, or 9")
        return s


class OfficerRegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    phone_number: str = Field(pattern=r"^[6-9][0-9]{9}$")
    password: str = Field(min_length=8, max_length=128)
    village_id: int = Field(gt=0)

    @field_validator("full_name")
    @classmethod
    def validate_full_name(cls, v: str) -> str:
        s = v.strip()
        if len(s) < 2:
            raise ValueError("Full name must contain at least 2 characters")
        return s

    @field_validator("phone_number")
    @classmethod
    def validate_phone_number(cls, v: str) -> str:
        s = v.strip()
        if not re.match(r"^[6-9][0-9]{9}$", s):
            raise ValueError("Mobile number must contain exactly 10 digits and start with 6, 7, 8, or 9")
        return s


class LoginRequest(BaseModel):
    identifier: str | None = Field(default=None, max_length=255)
    email: str | None = Field(default=None, max_length=255)
    password: str = Field(min_length=1, max_length=128)

    @model_validator(mode="after")
    def validate_identifier_present(self) -> "LoginRequest":
        val = self.identifier if self.identifier is not None else self.email
        if val is None or not str(val).strip():
            raise ValueError("Email or mobile number is required")
        return self

    @property
    def login_identifier(self) -> str:
        val = self.identifier if self.identifier is not None else self.email
        return str(val).strip()


class VillageOption(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    district: str
    taluka: str | None = None


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    email: EmailStr
    phone_number: str | None = None
    role: str
    village_id: int | None
    village: VillageOption | None = None


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse


class PendingOfficerResponse(BaseModel):
    id: int
    full_name: str
    email: EmailStr
    phone_number: str | None = None
    village: str
    district: str
