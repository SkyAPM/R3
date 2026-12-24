# Copyright 2023 SkyAPM org
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Wolfi ships security fixes faster than Debian and has far fewer packages, and the
# runtime stage carries no pip, so pip's vendored packages are no longer in the image.
FROM cgr.dev/chainguard/wolfi-base AS builder

RUN apk add --no-cache python-3.13 py3.13-pip

WORKDIR /app

COPY . /app

RUN python3.13 -m venv /venv \
  && /venv/bin/pip install --no-cache-dir grpcio-tools==1.80.0 packaging \
  && /venv/bin/python -m tools.grpc_gen \
  && /venv/bin/pip install --no-cache-dir . \
  && /venv/bin/pip uninstall -y pip \
  && rm -rf build

FROM cgr.dev/chainguard/wolfi-base

# python-3.13 pulls in pip's wheel for ensurepip, which vendors its own setuptools, urllib3
# and msgpack; scanners that unpack archives report their CVEs. Nothing at runtime uses it.
RUN apk add --no-cache python-3.13 \
  && rm -f /usr/share/python-wheels/pip-*.whl

ENV PYTHONUNBUFFERED=1 PATH=/venv/bin:$PATH

WORKDIR /app

COPY --from=builder /venv /venv
COPY --from=builder /app /app

# Expose the gRPC service port
EXPOSE 17128

# Set the entrypoint to run the gRPC service
ENTRYPOINT ["python", "-m", "servers.simple.run"]
