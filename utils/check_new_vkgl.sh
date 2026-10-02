#!/bin/bash

set -euo pipefail

SCRIPT_NAME="$(basename "$0")"

usage() {
  echo -e "This util script creates 3 reports:
- LB variants from the input that are LP in the current annotation resource
- LB variants from the input that are LP in the current clinvar resources
- LP variants from the input that are LB in the current annotation resource

usage: ${SCRIPT_NAME} --lb <arg> --lp <arg> --outputdir <arg>

  --lb <arg>                  VCF/BCF (.vcf, .vcf.gz, .bcf or .bcf.gz) with the likely benign (LB) variants
  --lp <arg>                  VCF/BCF (.vcf, .vcf.gz, .bcf or .bcf.gz) with the likely pathogenic (LP) variants
  --output <arg>           Parent directory for both the reports and the generated resources (samplesheets, decision trees, configs):
                              <outputdir>/resources/                     generated samplesheets, decision trees and configs
                              <outputdir>/vkgl_lb_previous_vkgl_lp/      report: LB variants that are LP in the current annotation resource
                              <outputdir>/vkgl_lp_previous_vkgl_lb/      report: LP variants that are LB in the current annotation resource
                              <outputdir>/vkgl_lb_clinvar_lp/            report: LB variants that are LP in the current clinvar resource
  -h, --help                  Print this message and exit"
}

# create the samplesheets for the LB and LP input files
create_samplesheets() {
  local -r resources_dir="${1}"
  local -r lb_vcf="${2}"
  local -r lp_vcf="${3}"

  printf 'project_id\tfamily_id\tindividual_id\tvcf\n' > "${resources_dir}/vkgl_lb.tsv"
  printf 'vkgl_lb_previous_vkgl_lp\tFAM0\tSAMPLE0\t%s\n' "${lb_vcf}" >> "${resources_dir}/vkgl_lb.tsv"

  printf 'project_id\tfamily_id\tindividual_id\tvcf\n' > "${resources_dir}/vkgl_lp.tsv"
  printf 'vkgl_lp_previous_vkgl_lb\tFAM0\tSAMPLE0\t%s\n' "${lp_vcf}" >> "${resources_dir}/vkgl_lp.tsv"

  printf 'project_id\tfamily_id\tindividual_id\tvcf\n' > "${resources_dir}/vkgl_lb_clinvar.tsv"
  printf 'vkgl_lb_clinvar_lp\tFAM0\tSAMPLE0\t%s\n' "${lb_vcf}" >> "${resources_dir}/vkgl_lb_clinvar.tsv"
}

create_decision_trees() {
  local -r resources_dir="${1}"

cat > "${resources_dir}/decision_tree_GRCh38_vkgl.json" << 'EOF'
{
  "rootNode": "vkgl",
  "nodes": {
    "vkgl": {
      "label": "VKGL",
      "description": "VKGL classification",
      "type": "CATEGORICAL",
      "field": "INFO/CSQ/VKGL_CL",
      "outcomeMap": {
        "P": {
          "nextNode": "exit_p"
        },
        "LP": {
          "nextNode": "exit_lp"
        },
        "VUS": {
          "nextNode": "exit_vus"
        },
        "LB": {
          "nextNode": "exit_lb"
        },
        "B": {
          "nextNode": "exit_b"
        }
      },
      "outcomeMissing": {
        "nextNode": "exit_d"
      },
      "outcomeDefault": {
        "nextNode": "exit_d"
      }
    },
    "exit_d": {
      "label": "Default",
      "description": "Default",
      "type": "LEAF",
      "class": "D"
    },
    "exit_b": {
      "label": "Benign",
      "description": "Benign",
      "type": "LEAF",
      "class": "Benign"
    },
    "exit_lb": {
      "label": "LB",
      "description": "Likely Benign",
      "type": "LEAF",
      "class": "LB"
    },
    "exit_vus": {
      "label": "VUS",
      "description": "Uncertain Significance",
      "type": "LEAF",
      "class": "VUS"
    },
    "exit_lp": {
      "label": "LP",
      "description": "Likely Pathogenic",
      "type": "LEAF",
      "class": "LP"
    },
    "exit_p": {
      "label": "P",
      "description": "Pathogenic",
      "type": "LEAF",
      "class": "P"
    }
  }
}
EOF

cat > "${resources_dir}/decision_tree_GRCh38_clinvar.json" << 'EOF'
{
  "rootNode": "clinVar",
  "nodes": {
    "clinVar": {
      "label": "ClinVar",
      "description": "ClinVar classification",
      "type": "BOOL_MULTI",
      "fields": [
        "INFO/CSQ/clinVar_CLNSIG"
      ],
      "outcomes": [
        {
          "description": "Conflict",
          "queries": [
            {
              "field": "INFO/CSQ/clinVar_CLNSIG",
              "operator": "contains_any",
              "value": [
                "Conflicting_classifications_of_pathogenicity"
              ]
            }
          ],
          "outcomeTrue": {
            "nextNode": "exit_c"
          }
        },
        {
          "description": "LP/P",
          "queries": [
            {
              "field": "INFO/CSQ/clinVar_CLNSIG",
              "operator": "contains_any",
              "value": [
                "Likely_pathogenic",
                "Pathogenic"
              ]
            }
          ],
          "outcomeTrue": {
            "nextNode": "exit_lp"
          }
        },
        {
          "description": "VUS",
          "queries": [
            {
              "field": "INFO/CSQ/clinVar_CLNSIG",
              "operator": "contains_any",
              "value": [
                "Uncertain_significance"
              ]
            }
          ],
          "outcomeTrue": {
            "nextNode": "exit_vus"
          }
        },
        {
          "description": "B/LB",
          "queries": [
            {
              "field": "INFO/CSQ/clinVar_CLNSIG",
              "operator": "contains_any",
              "value": [
                "Likely_benign",
                "Benign"
              ]
            }
          ],
          "outcomeTrue": {
            "nextNode": "exit_lb"
          }
        }
      ],
      "outcomeDefault": {
        "nextNode": "exit_d"
      },
      "outcomeMissing": {
        "nextNode": "exit_d"
      }
    },
    "exit_d": {
      "label": "Default",
      "description": "Default",
      "type": "LEAF",
      "class": "D"
    },
    "exit_c": {
      "label": "Conflict",
      "description": "Conflict",
      "type": "LEAF",
      "class": "Conflict"
    },
    "exit_lb": {
      "label": "LB",
      "description": "Likely Benign",
      "type": "LEAF",
      "class": "LB"
    },
    "exit_vus": {
      "label": "VUS",
      "description": "Uncertain Significance",
      "type": "LEAF",
      "class": "VUS"
    },
    "exit_lp": {
      "label": "LP",
      "description": "Likely Pathogenic",
      "type": "LEAF",
      "class": "LP"
    },
    "exit_p": {
      "label": "P",
      "description": "Pathogenic",
      "type": "LEAF",
      "class": "P"
    }
  }
}
EOF
}

# the config heredocs are unquoted so that the fully qualified decision tree path can be inserted,
# the configs contain no other '$', '`' or '\' characters
create_configs() {
  local -r resources_dir="${1}"

cat > "${resources_dir}/vkgl_keep_lp.cfg" << EOF
params { 
vcf {
    classify {
      GRCh38 {
        decision_tree = "${resources_dir}/decision_tree_GRCh38_vkgl.json"
      }
    }

    filter {
      classes = "LP,P"
      consequences = true
    }
        normalize {
      allow_invalid_ref = true //Throw error by default but allow users to choose to change this to a warning.
    }
}
}

process {
  withLabel: 'vcf_report' {
    cpus   = 4
    memory = { meta.project.sequencing_method == "WGS" ? 16.GB : 8.GB }
    time   = { meta.project.sequencing_method == "WGS" ? 55.m : 55.m }
  }
}
EOF

cat > "${resources_dir}/clinvar_keep_lp.cfg" << EOF
params { 
vcf {
    classify {
      GRCh38 {
        decision_tree = "${resources_dir}/decision_tree_GRCh38_clinvar.json"
      }
    }

    filter {
      classes = "LP,P"
      consequences = true
    }
        normalize {
      allow_invalid_ref = true //Throw error by default but allow users to choose to change this to a warning.
    }
}
}

process {
  withLabel: 'vcf_report' {
    cpus   = 4
    memory = { meta.project.sequencing_method == "WGS" ? 16.GB : 8.GB }
    time   = { meta.project.sequencing_method == "WGS" ? 55.m : 55.m }
  }
}
EOF

cat > "${resources_dir}/vkgl_keep_lb.cfg" << EOF
params { 
vcf {
    classify {
      GRCh38 {
        decision_tree = "${resources_dir}/decision_tree_GRCh38_vkgl.json"
      }
    }

    filter {
      classes = "LB,B"
      consequences = true
    }
        normalize {
      allow_invalid_ref = true //Throw error by default but allow users to choose to change this to a warning.
    }
}
}

process {
  withLabel: 'vcf_report' {
    cpus   = 4
    memory = { meta.project.sequencing_method == "WGS" ? 16.GB : 8.GB }
    time   = { meta.project.sequencing_method == "WGS" ? 55.m : 55.m }
  }
}
EOF
}

run_vip() {
  local -r resources_dir="${1}"
  local -r output_dir="${2}"

  ml vip

  vip -i "${resources_dir}/vkgl_lb.tsv" -c "${resources_dir}/vkgl_keep_lp.cfg" -w vcf -o "${output_dir}/vkgl_lb_previous_vkgl_lp" -resume
  vip -i "${resources_dir}/vkgl_lp.tsv" -c "${resources_dir}/vkgl_keep_lb.cfg" -w vcf -o "${output_dir}/vkgl_lp_previous_vkgl_lb" -resume
  vip -i "${resources_dir}/vkgl_lb_clinvar.tsv" -c "${resources_dir}/clinvar_keep_lp.cfg" -w vcf -o "${output_dir}/vkgl_lb_clinvar_lp" -resume
}

validate() {
  local -r lb_vcf="${1}"
  local -r lp_vcf="${2}"
  local -r output_dir="${3}"

  if [[ -z "${lb_vcf}" ]]; then
    echo -e "missing required --lb"
    usage
    exit 1
  fi

  if [[ ! -f "${lb_vcf}" ]]; then
    echo -e "--lb '${lb_vcf}' does not exist"
    exit 1
  fi

  if [[ "${lb_vcf}" != *.vcf && "${lb_vcf}" != *.vcf.gz && "${lb_vcf}" != *.bcf && "${lb_vcf}" != *.bcf.gz ]]; then
    echo -e "--lb '${lb_vcf}' is not a '.vcf', '.vcf.gz', '.bcf' or '.bcf.gz' file"
    exit 1
  fi

  if [[ -z "${lp_vcf}" ]]; then
    echo -e "missing required --lp"
    usage
    exit 1
  fi

  if [[ ! -f "${lp_vcf}" ]]; then
    echo -e "--lp '${lp_vcf}' does not exist"
    exit 1
  fi

  if [[ "${lp_vcf}" != *.vcf && "${lp_vcf}" != *.vcf.gz && "${lp_vcf}" != *.bcf && "${lp_vcf}" != *.bcf.gz ]]; then
    echo -e "--lp '${lp_vcf}' is not a '.vcf', '.vcf.gz', '.bcf' or '.bcf.gz' file"
    exit 1
  fi

  if [[ -z "${output_dir}" ]]; then
    echo -e "missing required --outputdir"
    usage
    exit 1
  fi

  if [[ -e "${output_dir}" && ! -d "${output_dir}" ]]; then
    echo -e "--outputdir '${output_dir}' exists but is not a directory"
    exit 1
  fi
}

main() {
  local -r args=$(getopt -a -n "${SCRIPT_NAME}" -o h --long lb:,lp:,output:,help -- "$@")
  # shellcheck disable=SC2181
  if [[ $? != 0 ]]; then
    usage
    exit 2
  fi

  local lb_vcf=""
  local lp_vcf=""
  local output_dir=""

  eval set -- "${args}"
  while :; do
    case "$1" in
      -h | --help)
        usage
        exit 0
        ;;
      --lb)
        lb_vcf="$2"
        shift 2
        ;;
      --lp)
        lp_vcf="$2"
        shift 2
        ;;
      --output)
        output_dir="$2"
        shift 2
        ;;
      --)
        shift
        break
        ;;
      *)
        usage
        exit 2
        ;;
    esac
  done

  validate "${lb_vcf}" "${lp_vcf}" "${output_dir}"

  # Resolve to absolute paths, since the pipeline runs from other work dirs
  lb_vcf="$(cd "$(dirname "${lb_vcf}")" && pwd)/$(basename "${lb_vcf}")"
  lp_vcf="$(cd "$(dirname "${lp_vcf}")" && pwd)/$(basename "${lp_vcf}")"

  mkdir -p "${output_dir}"
  output_dir="$(cd "${output_dir}" && pwd)"

  local -r resources_dir="${output_dir}/resources"
  mkdir -p "${resources_dir}"

  create_samplesheets "${resources_dir}" "${lb_vcf}" "${lp_vcf}"
  create_decision_trees "${resources_dir}"
  create_configs "${resources_dir}"
  run_vip "${resources_dir}" "${output_dir}"
}

main "${@}"