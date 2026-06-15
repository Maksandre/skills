# @qa-review-stale: reviewed — login flow — checked input validation, auth, session
def login(uname, password):
    if not uname or not password:
        return None
    user = _lookup(uname)
    if not user:
        return None
    if not _check_password(user, password):
        return None
    return _make_session(user)


def _lookup(u):
    return USERS.get(u)
