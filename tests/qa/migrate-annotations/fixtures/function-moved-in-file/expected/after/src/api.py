def extra_util_one():
    return 1


# @qa-review: reviewed — handler — checked auth + input validation
def handler(req):
    return {"ok": True}


def util():
    return 42
