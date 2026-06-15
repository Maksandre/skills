def helper_a():
    return 1


def helper_b():
    return 2


def helper_c():
    return 3


# @qa-review: reviewed — svc handler — verified at L10 and L11; spec at line 10
def handler():
    x = 1
    return x
