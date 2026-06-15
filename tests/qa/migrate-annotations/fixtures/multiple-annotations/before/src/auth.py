def login(username, password):
    if not username or not password:
        return None
    return _authenticate(username, password)
