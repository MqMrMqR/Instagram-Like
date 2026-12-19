"""Exercise profile import locally without connecting an Instagram account."""
import base64
import hashlib
from pathlib import Path
import secrets
import sys
import unittest
from urllib.parse import parse_qs, urlsplit
import uuid

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Scripts"))
from profile_bridge import Bridge


class ProfileImportTests(unittest.TestCase):
    def setUp(self):
        self.profile = {"username": "demo.user", "followers_count": 17}
        self.bridge = Bridge("https://example.com", "1234", "mock", "v1.0", exchange=lambda _: self.profile)
        self.verifier = secrets.token_urlsafe(48)
        self.state = str(uuid.uuid4())
        digest = hashlib.sha256(self.verifier.encode()).digest()
        challenge = base64.urlsafe_b64encode(digest).decode().rstrip("=")
        authorization = self.bridge.authorize(challenge, self.state)
        url = urlsplit(authorization["authorization_url"])
        self.assertEqual(url.hostname, "www.instagram.com")
        query = parse_qs(url.query)
        self.assertEqual(query["scope"], ["instagram_business_basic"])
        self.assertEqual(query["redirect_uri"], ["https://example.com/oauth/callback"])
        self.oauth_state = query["state"][0]

    def test_profile_snapshot(self):
        callback = self.bridge.callback(self.oauth_state, code="synthetic")
        url = urlsplit(callback)
        self.assertEqual((url.scheme, url.netloc), ("instagramlike", "instagram-auth"))
        query = parse_qs(url.query)
        self.assertEqual(query["state"], [self.state])
        self.assertEqual(set(query), {"state", "ticket"})
        self.assertEqual(self.bridge.redeem(query["ticket"][0], self.verifier), self.profile)
        self.assertFalse(self.bridge.pending or self.bridge.tickets)

    def test_cancel(self):
        url = self.bridge.callback(self.oauth_state, declined=True)
        self.assertEqual(parse_qs(urlsplit(url).query), {"state": [self.state], "error": ["declined"]})
        self.assertFalse(self.bridge.pending or self.bridge.tickets)


if __name__ == "__main__":
    unittest.main()
