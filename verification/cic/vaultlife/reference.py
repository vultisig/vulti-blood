"""Independent mathematical translations. Line ranges refer to the git objects pinned in upstream.sha256."""


def translate(c):
    return {

        # Setup.swift 75, 202–227, 382–400, 440–469, 480–485. ready and create_ready are Blood-only scheduling checks.
        'other_id': f"if two {{ ret == {c['EMERGENCY_ID']} }} else if me == 2 {{ ret == 3 }} else {{ ret == 2 }}",
        'assigned': f"if specified {{ (n == 2 && id == 2 || n == 3 && (id == 2 || id == 3)) == ret }} else {{ ret == (id == 2 || id == 3) }}",
        'ready': f"ret == (!duplicate && mine && (!two || key))",
        'create_ready': f"ret == (pieces == 3 && sides == ready_count)",
        'host_share': f"ret == (n.to_u64() == sender && (if named {{ two && to == {c['EMERGENCY_ID']} && !key }} else {{ !mine }}))",
        'guest_share': f"if two {{ ret == (!duplicate && !named && (f == 1 || f == {c['EMERGENCY_ID']})) }} else {{ ret == (f == 1) }}",
        'guest_peer': f"ret == (piece && sender == expected.to_u64())",
        'one_device_agreement': f"ret == (spare_matches && code_matches)",
        'guest_key': f"ret == (agrees && id == {c['EMERGENCY_ID']} && two)",

        # merge.rs 116–127, 173–176, 234–244, 250–256, 330–364 and totp.rs 32–38. keep_stamp covers the extra Blood compaction guard.
        'algorithm': 'match a { .Sha1 => ret == 0, .Sha256 => ret == 1, .Sha512 => ret == 2 }',
        'replace_field': 'if a == b { ret == prefer } else { ret == (b > a) }',
        'winner': '(ret >= a && ret >= b) && (ret == a || ret == b)',
        'include_version': 'ret == (same && !other_deleted && !deleted)',
        'birth': 'if candidate == 0 { ret == oldest } else if oldest == 0 { ret == candidate } else { ret > 0 && ret <= oldest && ret <= candidate && (ret == oldest || ret == candidate) }',
        'field_missing': 'ret == !(same && (equal_stamp || values_only))',
        'merge_needed': 'ret == (!all_fields || (!values_only && (!same_birth || !same_history)))',
        'keep_stamp': 'ret == (before == 18446744073709551615 || before > at)',
        'compact_read': 'ret <= at && (if s < at { ret == s } else { ret == at })',

        # backup.rs 161–204, 211–217, 319–335, vault.rs 679–683 and Storage.swift 61–74.
        'preamble': f"ret == (size >= {c['PREAMBLE_LEN']} && magic == {c['MAGIC']} && version == {c['BACKUP_VERSION']} && declared >= 64 && declared <= {c['MAX_PRELUDE']})",
        'partition': f"ret == (size == {c['PREAMBLE_LEN']} + len && public_size <= {c['MAX_PUBLIC']} && public_size.to_u64() + 68 <= len)",
        'same_keys': 'ret == (pq && ec && entry)',
        'blob_entry': f"ret == (!duplicate && valid && size >= 1 && size <= {c['MAX_BLOB']})",
        'advance': 'ret >= at && ret <= total && (if matches && size <= total - at { ret == at + size } else { ret == at })',
        'blob_accepted': 'ret == (matches && size <= total - at)',
        'no_trailer': 'ret == (total == at)',
        'changed': 'ret == !(newest == saved_newest && count == saved_count)',
        'due_backup': f"if marked {{ ret == (changed_state && now >= at + {c['REMINDER']}) }} else {{ ret == !empty }}",

        # emergency.rs 267–275, 302–316, 361–379, 416–444, 481–508, 680–688 and EmergencyKey.swift 81–92.
        'seal_code': f"ret == (length == {c['SEALED_LEN']} && format == {c['SEALED_FORMAT']} && id == {c['EMERGENCY_ID']})",
        'wire_size': f"(v == {c['VERSION']} && ret == {c['LEN']}) || (v == {c['VERSION_WITH_SPARE']} && ret == {c['SPARE_TEXT']}) || (v == {c['OLD_VERSION']} && ret == {c['OLD_LEN']}) || (v == {c['OLD_VERSION_WITH_SPARE']} && ret == {c['OLD_SPARE_TEXT']}) || (v != {c['VERSION']} && v != {c['VERSION_WITH_SPARE']} && v != {c['OLD_VERSION']} && v != {c['OLD_VERSION_WITH_SPARE']} && ret == 0)",
        'wire_gate': f"ret == (size == n && size > 1 && cost >= {c['MIN_COST']} && cost <= {c['MAX_COST']})",
        'hidden_format': f"ret == ((length == {c['SEALED_LEN']} && format == {c['SEALED_FORMAT']}) || (length == {c['OLD_SEALED_LEN']} && format == {c['OLD_SEALED_FORMAT']}))",
        'body_size': f"ret == (length == {c['OLD_BODY']} || length == {c['BODY']})",
        'phrase_gate': f"ret == (!same && n >= {c['MIN_PASSPHRASE']})",
        'share_id': f"if epoch != current {{ ret == 0 }} else if first {{ ret == {c['EMERGENCY_ID']} }} else if second {{ ret == {c['SPARE_ID']} }} else {{ ret == 0 }}",
        'root_check': 'ret == (id != 0 && (!has_root || !device_root || matches))',
        'restore_order': 'if a == b { if forward { ret == 1 } else if reverse { ret == 2 } else { ret == 0 } } else { ret == 0 }',
        'opened_size': f"if version == {c['VERSION']} || version == {c['VERSION_WITH_SPARE']} {{ ret == {c['BODY']} }} else {{ ret == {c['OLD_BODY']} }}",

        # Storage.swift 120–130, 637–665, 692–707 and CodeAsks.swift 35, 189–203, 240–265, 332–337.
        'pending': f"ret == (new_epoch > old_epoch && listed && id != device)",
        'unconfirmed': f"ret == (pending && listed && !acknowledged)",
        'previous_share': f"ret == (count > 0)",
        'decoy_confirm': f"ret == (!decoy && slot != 0 && found && epoch == requested && changed)",
        'answer': f"ret == (same && !answered && now < at + {c['LIFE']})",
        'answer_step': f"ret == (answered || (same && live))",
        'ask_since': f"ret == (!answered && created >= at && now < created + {c['LIFE']})",
        'expire_request': f"ret == (now >= at && now - at >= {c['LIFE']})",

        # vault.rs 633–637, 679–683, 809–855, 916–951, 970–983,
        # 1013–1028, 1110–1115 and cosign.rs 24–34.
        'public_matches': 'ret == (entry_decoded && entry_same && ec_same && pq_decoded && pq_same)',
        'public_same': 'ret == (entry && ec && pq)',
        'cached': 'ret == (authenticated && same && (!prior || candidate >= best))',
        'record': 'if !opened || !parsed || (tag && !verified) { ret == 0 } else if tag { ret == 2 } else { ret == 1 }',
        'authored': 'ret == (opened && tag && verified)',
        'persistable': 'ret == !(present && piece != 0)',
        'tombstone': 'if deleted && (history || url) { ret == false } else { ret == (history || url) }',
        'is_cosigner': f"ret == (id >= {c['FIRST']} && id <= {c['LAST']})",
        'cosigner_piece': f"ret == (id >= {c['FIRST']} && id <= {c['LAST']} && !deleted && present && !alone && !fixed && available)",
        'quick_code': 'if card { if cvv_piece { ret == 2 } else { ret == 0 } } else if present && alone { ret == 1 } else if present && piece { ret == 2 } else { ret == 0 }',
        'local_envelope': 'if length < 24 { ret == 0 } else if length < 24 + 16 || !verified { ret == 1 } else { ret == 2 }',
    }
