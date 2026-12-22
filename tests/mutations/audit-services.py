mutate(
    "tools/audit_services.py",
    '    return findings\n\n\ndef dump(flavour, class_name):\n',
    '    return []\n\n\ndef dump(flavour, class_name):\n',
    "audit-services: a service can disappear from the expected matrix",
    expect="a removed service did not fail the audit",
    script="validate.py",
)
mutate(
    "tools/audit_services.py",
    'if not any(effect["t0"] in (FRIEND, GROUP) for effect in effects):\n',
    'if not any(effect["t0"] in (1, FRIEND, GROUP) for effect in effects):\n',
    "audit-services: a spell that reaches the caster alone passes for a service",
    expect="a wrong target was judged",
    script="validate.py",
)
mutate(
    "tools/audit_services.py",
    'if want != bool(service.get("groupOnly")):\n',
    'if False:\n',
    "audit-services: a spell for the group passes as one for anybody",
    expect="a wrong target was judged",
    script="validate.py",
)
