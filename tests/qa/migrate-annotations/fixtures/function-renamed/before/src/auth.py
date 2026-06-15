def public_api_v2():
    return "v2"


def authenticate_user(uname, pwd):
    if not uname or not pwd:
        return None
    return _authenticate(uname, pwd)
