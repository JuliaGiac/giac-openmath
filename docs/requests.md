# Evaluating requests: test/fixtures/requests.json

A request to GIAC is a `scscp1.procedure_call` (see
[private-cds.md](private-cds.md)). This page is the contract of a program that
evaluates one and answers it, as Giac.jl's GiacOpenMathExt does. The
requests corpus, `test/fixtures/requests.json`, tests it.

## The request

```
OMATTR(scscp1.call_id → "42", scscp1.option_runtime → 5000,        optional
  scscp1.procedure_call(
    OMATTR(giac_procedures1.premises → relation1.gt(x, 0),          optional
           giac_procedures1.complex_mode → logic1.false,
      giac_procedures1.simplify(arith1.root(x^2, 2)))))
```

- **Enabled by the evaluator itself:** `scscp1` and `giac_procedures1`, since
  evaluating requests is its purpose. The other CDs follow the reading rules:
  `prog1` (assignment, which changes the session) and `giac_math1` only when
  the caller enables them.
- **The procedure** is one of the table's `[[procedure]]` entries. Its GIAC
  pattern gives the GIAC input, and its arguments are read like any OpenMath
  object (official CDs, or enabled ones).
- **GIAC's settings** are the semantic attributions on the request
  (`[[procedure_option]]`):
  - `premises`: GIAC's `assume` for the call only. A relation, `logic1.and`
    or `logic1.or` of relations, or `set1.in(x, setname1.R)` for
    `assume(x, real)`.
  - `complex_mode`: `logic1.true` or `logic1.false`, GIAC's `complex_mode`
    for the call.

  After the call, every variable and setting gets its previous state back.
- **scscp1's options** are attributions on the `procedure_call` application:
  - `call_id` comes back with the answer;
  - `option_return_object` is the default answer, a result object;
  - `option_runtime` (milliseconds) is GIAC's time limit for the call. An
    evaluator that cannot apply a time limit answers `procedure_terminated`
    rather than ignore it.

  Any other option is refused the same way: an option the evaluator does not
  apply is never ignored.

## The answer

Always an answer, never an exception, whatever the request holds:

- **Completed:** `scscp1.procedure_completed(result)`. When there is a
  `call_id`, or when GIAC printed messages, it is wrapped in an `OMATTR` with
  `scscp1.call_id` (the request's) and `scscp1.info_message`, an `OMSTR`
  holding GIAC's messages, one per line.
- **Terminated:** `scscp1.procedure_terminated(OME(scscp1.error_system_specific,
  OMSTR(reason)))`, with the `call_id` attribution when there is one. The
  reason says why:
  - the request was refused by the reading rules (a CD not enabled, a request
    outside its envelope, a procedure the table does not list…);
  - GIAC raised an error;
  - the time limit passed;
  - the result has no OpenMath form.

The result is GIAC's answer written to OpenMath by the table: official CDs,
or the enabled ones. GIAC's values that the table does not map (lists, for
instance, which `solve` returns) give `procedure_terminated`, with a reason
that contains "no OpenMath form". Two procedures transform GIAC's answer:

- `series`: the part before GIAC's order term (`order_size`), which has no
  OpenMath form. In GIAC, `convert(series(e, v, a, n), polynom)`.
- `evalf`: a float (`OMF`). A float of more digits than a double has no
  OpenMath form yet: the answer is terminated rather than rounded.

The relation of the result to the request is the one `giac_procedures1`
states, under the premises (see [private-cds.md](private-cds.md)).

## The corpus

```json
{ "name": "premises: simplify the square root of x^2 for x > 0",
  "request": { "kind": "OMA", "applicant": { "kind": "OMS", "cd": "scscp1", "name": "procedure_call" }, "arguments": [ … ] },
  "completed": { "giac_source": "simplify(sqrt(x^2))", "assume": ["x>0"], "value": "x" } }
```

| Field | Meaning |
|---|---|
| `name` | Unique. |
| `request` | The request, in the OpenMath 2.0 JSON encoding (the root object, without `OMOBJ`). |
| `options` | Optional: `{"enable": [...]}`, the CDs the caller enables. |
| `completed` | The answer is `procedure_completed`. `giac_source` is the GIAC input that computes it, under `assume` (GIAC's `assume` arguments, for the call) and `complex_mode`. `value` is GIAC input of the value the result must equal (their difference simplifies to 0, or they print the same). `call_id` is the `call_id` the answer carries. |
| `terminated` | The answer is `procedure_terminated`; `reason_contains` is a substring of its reason. |
| `note` | Why the case is there, when it is not obvious. |

`just test` checks the corpus against the table: completed requests use
listed procedures and options, and their settings match their options.
`just test-giac` checks, through Giac.jl, that each completed case's GIAC
source, under its settings, has its value. An evaluator tests itself on the
corpus: it must give the value, or terminate with the reason. A case that
assigns (`prog1.assignment`) sets the session's variable `a`, which the
evaluator's tests purge.
