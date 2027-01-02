FROM timbru31/ruby-node:3.4@sha256:5e7da4cdeedcb4b89bd04ae45b21f6fff22c7de881db6899cc2c1eff6ad5c206

WORKDIR /usr/src/app

COPY Gemfile Gemfile.lock ./

RUN bundle install

COPY . .

ENV JEKYLL_ENV=production

RUN bundle exec jekyll build
