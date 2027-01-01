FROM ruby:3.4.13 AS base

ARG RACK_ENV
RUN mkdir /18xx
WORKDIR /18xx
RUN git config --global --add safe.directory /18xx

RUN if [ "$RACK_ENV" = "development" ]; \
    then \
      curl -s https://registry.npmjs.org/esbuild-linux-64/-/esbuild-linux-64-0.14.36.tgz | tar xz; \
      mv package/bin/esbuild /usr/local/bin && rm -rf package; \
    fi;

COPY Gemfile Gemfile.lock ./
RUN if [ "$RACK_ENV" = "production" ]; \
    then bundle config set without 'test development'; \
    fi; \
    bundle install;

CMD bundle exec rake dev_up && \
    bundle exec rerun --background -i 'build/*' -i 'public/*' 'pitchfork -c config/pitchfork.rb'

# the dev config stops at base because it mounts the repo at /18xx; only the
# default target, which has to stay last, needs the code
FROM base
COPY . .
