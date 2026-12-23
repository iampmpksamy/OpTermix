-- One JSON line per audit event with its chain fields, for scripts/m13/audit-chain-check.py. Run as the administrator.
SELECT jsonb_build_object('chain', coalesce(organization_id::text, 'instance'), 'seq', chain_seq, 'prev', encode(prev_hash, 'hex'), 'hash', encode(row_hash, 'hex'),
  'event', jsonb_build_object('v', 1, 'id', id, 'received_at_us', (extract(epoch FROM received_at) * 1000000)::bigint, 'occurred_at_us', (extract(epoch FROM occurred_at) * 1000000)::bigint,
    'organization_id', organization_id, 'event_type', event_type, 'outcome', outcome, 'actor_kind', actor_kind, 'actor_user_id', actor_user_id, 'actor_device_id', actor_device_id,
    'actor_service_id', actor_service_id, 'session_ref', session_ref, 'machine_id', machine_id, 'detail', detail, 'legacy_detail', legacy_detail))
  FROM activity.security_audit_events ORDER BY organization_id, chain_seq;
