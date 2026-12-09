#!/usr/bin/env bats

setup() {
    ml SAMtools

    RESOURCES="${BATS_TEST_DIRNAME}/../resources"
    OUTDIR="${BATS_TEST_DIRNAME}/../output"
    SCRIPT="${BATS_TEST_DIRNAME}/../../../utils/create_vkgl_tsv.sh"

    mkdir -p "${OUTDIR}"
}

run_vkgl() {
    run "${SCRIPT}" \
        -i "$1" \
        -f "${RESOURCES}/vkgl_test_GRCh38.fasta" \
        -a "${RESOURCES}/vkgl_test_assembly_report.txt" \
        -g "${RESOURCES}/vkgl_test_gene2refseq.gz" \
        -o "$2"
    echo "status: ${status}" >&3
    echo "output: ${output}" >&3
}

@test "VKGL private consensus test" {
    out="${OUTDIR}/vkgl_test_output_private.tsv"
    expected="${RESOURCES}/vkgl_private_expected.tsv"
    rm -f "${out}"

    run_vkgl "${RESOURCES}/private_input.csv" "${out}"
    [ "${status}" -eq 0 ]
    [ -s "${out}" ]

    run diff -u "${expected}" "${out}"
    echo "${output}" >&3
    [ "${status}" -eq 0 ]
}

@test "VKGL public consensus test" {
    out="${OUTDIR}/vkgl_test_output_public.tsv"
    expected="${RESOURCES}/vkgl_public_expected.tsv"
    rm -f "${out}"

    run_vkgl "${RESOURCES}/public_input.csv" "${out}"
    [ "${status}" -eq 0 ]
    [ -s "${out}" ]

    run diff -u "${expected}" "${out}"
    echo "${output}" >&3
    [ "${status}" -eq 0 ]
}