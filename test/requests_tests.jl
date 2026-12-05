# The requests corpus test/fixtures/requests.json, checked against the table without
# GIAC (its GIAC side is in test/giac/giac_tests.jl).

@testsnippet Requests begin
    include(joinpath(@__DIR__, "..", "scripts", "table.jl"))
    using JSON
    table = load_table()
    requests = JSON.parsefile(joinpath(@__DIR__, "fixtures", "requests.json"))
    cases = requests["cases"]
    env = table["envelope"]
    key(o) = o["cd"] * "." * o["name"]
    # the request inside the optional OMATTR of scscp1's options, and its options
    function unwrap(o)
        pairs = Any[]
        if o["kind"] == "OMATTR"
            append!(pairs, o["attributes"])
            o = o["object"]
        end
        return o, pairs
    end
    is_call(o) = o["kind"] == "OMA" && o["applicant"]["kind"] == "OMS" && key(o["applicant"]) == env["call"]
    procedure_heads = Set(p["om"][1] for p in table["procedure"])
    option_keys = Set(o["om"] for o in table["procedure_option"])
end

@testitem "the requests corpus has the expected format" setup = [Requests] begin
    @test requests["format"] == 1
    @test allunique(c["name"] for c in cases)
    for c in cases
        @test issubset(keys(c), ["name", "request", "options", "completed", "terminated", "note"])
        @test haskey(c, "completed") ⊻ haskey(c, "terminated")
        if haskey(c, "completed")
            @test issubset(keys(c["completed"]), ["giac_source", "value", "assume", "complex_mode", "call_id"])
            @test c["completed"]["giac_source"] isa String && c["completed"]["value"] isa String
        else
            @test keys(c["terminated"]) == Set(["reason_contains"])
        end
    end
end

@testitem "a completed request is a listed procedure, in its envelope, with listed options" setup = [Requests] begin
    for c in cases
        haskey(c, "completed") || continue
        o, call_options = unwrap(c["request"])
        @test is_call(o)
        @test all(p -> key(p[1]) in option_keys || startswith(key(p[1]), "scscp1."), call_options)
        req, req_options = unwrap(only(o["arguments"]))
        @test key(req["applicant"]) in procedure_heads
        @test all(p -> key(p[1]) in option_keys, req_options)
        # GIAC's settings in the expectation are those the request's options ask
        names = Set(key(p[1]) for p in req_options)
        @test haskey(c["completed"], "assume") == ("giac_procedures1.premises" in names)
        @test haskey(c["completed"], "complex_mode") == ("giac_procedures1.complex_mode" in names)
        # the call_id comes back when the request gives one
        ids = [p[2]["string"] for p in call_options if key(p[1]) == "scscp1.call_id"]
        @test get(c["completed"], "call_id", nothing) == (isempty(ids) ? nothing : only(ids))
    end
end

@testitem "the requests corpus has each kind of answer" setup = [Requests] begin
    @test any(c -> haskey(c, "completed"), cases)
    @test any(c -> haskey(c, "terminated"), cases)
    @test any(c -> haskey(get(c, "completed", Dict()), "assume"), cases)
    @test any(c -> haskey(get(c, "completed", Dict()), "complex_mode"), cases)
    @test any(c -> haskey(get(c, "completed", Dict()), "call_id"), cases)
end
