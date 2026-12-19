"""Development Instagram Login bridge. Python standard library only; never logs tokens.
Run behind HTTPS after configuring your own Meta Instagram app. Not started by Xcode.
"""
import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CALLBACK = 'instagramlike://instagram-auth'
SCOPE = 'instagram_business_basic'


class BridgeError(Exception):
    def __init__(self, message, status=400):
        super().__init__(message)
        self.status = status


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class Bridge:
    def __init__(self, origin, app_id, secret, version, exchange=None, clock=time.time):
        parsed = urllib.parse.urlsplit(origin)
        if parsed.scheme != 'https' or not parsed.hostname or parsed.path not in ('', '/') or parsed.query or parsed.fragment or parsed.username:
            raise BridgeError('PUBLIC_ORIGIN must be an HTTPS origin without a path.')
        if not app_id.isdigit() or not secret or not re.fullmatch(r'v\d+\.\d+', version):
            raise BridgeError('Configure the Instagram App ID, Instagram App Secret, and supported Graph API version.')
        self.origin = origin.rstrip('/')
        self.app_id, self.secret, self.version = app_id, secret, version
        self.redirect = self.origin + '/oauth/callback'
        self.exchange = exchange or self.exchange_code
        self.clock = clock
        self.pending, self.tickets = {}, {}
        self.lock = threading.RLock()

    def prune(self):
        now = self.clock()
        for table in (self.pending, self.tickets):
            for key in [k for k, v in table.items() if v['expires'] <= now]:
                del table[key]

    def config(self):
        return dict(app_id=self.app_id, redirect_uri=self.redirect, scope=SCOPE)

    def authorize(self, challenge, state):
        if not re.fullmatch(r'[A-Za-z0-9_-]{43}', challenge or '') or not re.fullmatch(r'[A-Za-z0-9-]{32,100}', state or ''):
            raise BridgeError('Invalid state or verifier challenge.')
        with self.lock:
            self.prune()
            if len(self.pending) >= 250:
                raise BridgeError('Too many pending sign-ins.', 429)
            oauth_state = secrets.token_urlsafe(32)
            self.pending[oauth_state] = dict(challenge=challenge, state=state, expires=self.clock() + 600)
        url = 'https://www.instagram.com/oauth/authorize?' + urllib.parse.urlencode(dict(
            client_id=self.app_id, redirect_uri=self.redirect, response_type='code', scope=SCOPE,
            state=oauth_state, force_reauth='true'))
        return dict(authorization_url=url)

    def callback(self, oauth_state, code=None, declined=False):
        with self.lock:
            self.prune()
            pending = self.pending.pop(oauth_state, None)
        if pending is None:
            raise BridgeError('Sign-in expired or state was invalid.')
        if declined or not code:
            return CALLBACK + '?' + urllib.parse.urlencode(dict(state=pending['state'], error='declined'))
        # Meta code and tokens remain on the bridge. Only a short-lived ticket goes to iOS.
        try:
            profile = self.exchange(code)
        except Exception:
            return CALLBACK + '?' + urllib.parse.urlencode(dict(state=pending['state'], error='exchange_failed'))
        if not re.fullmatch(r'[a-z0-9._]{1,30}', profile.get('username', '')):
            raise BridgeError('Meta did not return a valid connected username.')
        with self.lock:
            ticket = secrets.token_urlsafe(32)
            self.tickets[ticket] = {**pending, 'profile': profile, 'expires': self.clock() + 60}
        return CALLBACK + '?' + urllib.parse.urlencode(dict(state=pending['state'], ticket=ticket))

    def redeem(self, ticket, verifier):
        if not re.fullmatch(r'[A-Za-z0-9._~-]{43,128}', verifier or ''):
            raise BridgeError('Invalid verifier.')
        challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip('=')
        with self.lock:
            self.prune()
            entry = self.tickets.get(ticket)
            if not entry or not hmac.compare_digest(entry['challenge'], challenge):
                raise BridgeError('Ticket expired or verifier did not match.', 401)
            del self.tickets[ticket]
        return entry['profile']

    def api(self, url, data=None, token=None):
        headers = {'Accept': 'application/json'}
        if token:
            headers['Authorization'] = 'Bearer ' + token
        payload = None
        if data is not None:
            headers['Content-Type'] = 'application/x-www-form-urlencoded'
            payload = urllib.parse.urlencode(data).encode()
        request = urllib.request.Request(url, data=payload, headers=headers)
        try:
            with urllib.request.build_opener(NoRedirect()).open(request, timeout=20) as response:
                content = response.read(1_000_001)
                if len(content) > 1_000_000:
                    raise BridgeError('Meta response too large.', 502)
                return json.loads(content)
        except (urllib.error.URLError, ValueError):
            raise BridgeError('Meta could not complete the authorized request.', 502) from None

    def exchange_code(self, code):
        result = self.api('https://api.instagram.com/oauth/access_token', data=dict(
            client_id=self.app_id, client_secret=self.secret, grant_type='authorization_code',
            redirect_uri=self.redirect, code=code))
        if 'data' in result:
            result = result['data'][0]
        token = result.get('access_token')
        if not token:
            raise BridgeError('Meta did not return an access token.', 502)
        base = 'https://graph.instagram.com/' + self.version
        identity = self.api(base + '/me?fields=user_id,username', token=token)
        if 'data' in identity:
            identity = identity['data'][0]
        profile = {key: str(identity[key]) for key in ('username', 'user_id') if identity.get(key) is not None}
        profile['username'] = profile.get('username', '').lower()
        identifier = profile.get('user_id') or str(result.get('user_id', ''))
        if identifier.isdigit():
            # Optional fields depend on the selected product, permissions and API version.
            # Never replace them with invented counts if Meta does not make them available.
            for fields in ('name,profile_picture_url', 'followers_count,follows_count,media_count', 'biography,website'):
                try:
                    extra = self.api(base + '/' + identifier + '?fields=' + fields, token=token)
                    profile.update({k: v for k, v in extra.items() if k in fields.split(',') and v is not None})
                except BridgeError:
                    pass
        profile.pop("user_id", None)
        return profile


def handler_for(bridge):
    class Handler(BaseHTTPRequestHandler):
        server_version = 'ProfileImportBridge'
        def log_message(self, *_):
            pass  # Request URLs may contain OAuth codes; do not write them to logs.
        def reply(self, status, body=None, location=None):
            payload = json.dumps(body or {}).encode()
            self.send_response(status)
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Referrer-Policy', 'no-referrer')
            self.send_header('X-Content-Type-Options', 'nosniff')
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(payload)))
            if location:
                self.send_header('Location', location)
            self.end_headers()
            self.wfile.write(payload)
        def body(self):
            try:
                length = int(self.headers.get('Content-Length', '0'))
                if not 0 < length <= 8192 or self.headers.get_content_type() != 'application/json':
                    raise ValueError()
                value = json.loads(self.rfile.read(length))
                if not isinstance(value, dict) or not all(isinstance(v, str) for v in value.values()):
                    raise ValueError()
                return value
            except (ValueError, TypeError):
                raise BridgeError('Invalid JSON body.') from None
        def dispatch(self):
            path = urllib.parse.urlsplit(self.path)
            if self.command == 'GET' and path.path == '/v1/instagram/config':
                return self.reply(200, bridge.config())
            if self.command == 'POST' and path.path == '/v1/instagram/authorize':
                body = self.body()
                return self.reply(200, bridge.authorize(body.get('challenge'), body.get('state')))
            if self.command == 'GET' and path.path == '/oauth/callback':
                query = urllib.parse.parse_qs(path.query, keep_blank_values=True)
                if any(len(v) != 1 for v in query.values()):
                    raise BridgeError('Duplicate callback parameters.')
                location = bridge.callback(query.get('state', [''])[0], query.get('code', [None])[0], 'error' in query)
                return self.reply(302, location=location)
            if self.command == 'POST' and path.path == '/v1/instagram/token':
                body = self.body()
                return self.reply(200, bridge.redeem(body.get('ticket'), body.get('verifier')))
            raise BridgeError('Not found.', 404)
        def do_request(self):
            try:
                self.dispatch()
            except BridgeError as error:
                self.reply(error.status, dict(error=str(error)))
            except Exception:
                self.reply(500, dict(error='The connection service could not complete the request.'))
        do_GET = do_POST = do_request
    return Handler


if __name__ == '__main__':
    try:
        app = Bridge(os.environ.get('PUBLIC_ORIGIN', ''), os.environ.get('INSTAGRAM_APP_ID', ''),
                     os.environ.get('INSTAGRAM_APP_SECRET', ''), os.environ.get('INSTAGRAM_GRAPH_VERSION', ''))
    except BridgeError as error:
        raise SystemExit(str(error))
    # HTTPS must terminate at your configured reverse proxy. Never expose this HTTP listener directly.
    server = ThreadingHTTPServer(('127.0.0.1', int(os.environ.get('PORT', '8765'))), handler_for(app))
    print('Instagram bridge listening on loopback. No credentials are logged. Stop with Control-C.')
    server.timeout = 5
    while True:
        server.handle_request()
        with app.lock:
            app.prune()
