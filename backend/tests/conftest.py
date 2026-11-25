import os
import sys
import tempfile
from pathlib import Path

import pytest

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

database_file = tempfile.NamedTemporaryFile(
    prefix="gramsaksham-pytest-",
    suffix=".db",
    delete=False,
)
database_file.close()
TEST_DATABASE_PATH = Path(database_file.name)
TEST_UPLOAD_DIRECTORY = tempfile.TemporaryDirectory(
    prefix="gramsaksham-pytest-uploads-"
)

os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DATABASE_PATH.as_posix()}"
os.environ["UPLOAD_DOCUMENTS_DIR"] = TEST_UPLOAD_DIRECTORY.name
os.environ["TESTING"] = "true"

import app.models
from app.db.session import Base, engine


@pytest.fixture(scope="module", autouse=True)
def isolate_database_between_modules():
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield


@pytest.fixture(scope="session", autouse=True)
def cleanup_isolated_test_resources():
    yield
    engine.dispose()
    TEST_DATABASE_PATH.unlink(missing_ok=True)
    TEST_UPLOAD_DIRECTORY.cleanup()
