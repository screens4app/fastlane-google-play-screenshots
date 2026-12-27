FROM ruby:3.4-slim
RUN apt-get update && apt-get install -y --no-install-recommends build-essential && gem install fastlane -v 2.243.0 --no-document
ENV LANG=C.UTF-8 FASTLANE_SKIP_UPDATE_CHECK=1 FASTLANE_OPT_OUT_USAGE=1
WORKDIR /work
