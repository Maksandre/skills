# @qa-review: reviewed — login flow — checked input validation, auth, session
def login(username, password):
    if not username or not password:
        return None
    user = _lookup(username)
    if not user:
        return None
    if not _check_password(user, password):
        return None
    return _make_session(user)


def _lookup(u):
    return USERS.get(u)
