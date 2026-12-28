# Airflow plus the two things the pipeline runs: the project's Python code
# (in its own virtual environment) and dbt Fusion.
FROM apache/airflow:slim-3.4.1-python3.12

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates gzip \
    && rm -rf /var/lib/apt/lists/*

# dbt Fusion, pinned to the version used locally. The download is checked
# against its published SHA-256 before it's unpacked.
ARG DBT_FUSION_VERSION=2.0.14
ARG TARGETARCH
RUN case "${TARGETARCH}" in \
        arm64) target=aarch64-unknown-linux-gnu ;; \
        amd64) target=x86_64-unknown-linux-gnu ;; \
        *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && base="https://public.cdn.getdbt.com/fs/cli/fs-v${DBT_FUSION_VERSION}-${target}.tar.gz" \
    && cd /tmp \
    && curl -fsSL -o dbt.tar.gz "${base}" \
    && echo "$(curl -fsSL "${base}.sha256" | cut -d' ' -f1)  dbt.tar.gz" | sha256sum -c - \
    && tar -xzf dbt.tar.gz -C /usr/local/bin dbt \
    && rm dbt.tar.gz

COPY --from=ghcr.io/astral-sh/uv:0.12.12 /uv /usr/local/bin/uv

USER airflow

# Airflow's own packages, pinned with Airflow's constraints file.
ARG AIRFLOW_CONSTRAINTS=https://raw.githubusercontent.com/apache/airflow/constraints-3.4.1/constraints-3.12.txt
RUN pip install --no-cache-dir \
    "apache-airflow[postgres]==3.4.1" \
    apache-airflow-providers-databricks==7.26.0 \
    apache-airflow-providers-standard==1.22.1 \
    --constraint "${AIRFLOW_CONSTRAINTS}"

# The project's dependencies, from its lock file, in a separate environment so
# they can't clash with Airflow's. The code itself is mounted at run time.
COPY --chown=airflow:root pyproject.toml uv.lock /opt/airflow/project-deps/
RUN cd /opt/airflow/project-deps \
    && UV_PROJECT_ENVIRONMENT=/opt/airflow/project-venv UV_PYTHON_DOWNLOADS=never \
       uv sync --frozen --no-dev --no-install-project