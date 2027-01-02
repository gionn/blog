FROM timbru31/ruby-node:3.4-22@sha256:1a4e070978a765c439c1cb07ee486df3c7c3adc3f3f82d2e5b81341202b5799d

WORKDIR /usr/src/app

COPY Gemfile Gemfile.lock ./

RUN bundle install

COPY . .

ENV JEKYLL_ENV=production

RUN bundle exec jekyll build
