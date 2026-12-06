return {
  id = 'Test', uid = 'aBcDeFgHiJk', regionType = 'icon',
  actions = {init = {custom = source('code/start.lua')}},
  triggers = {[2] = {trigger = {custom = source('code/check.lua', 'function')}}},
  unknown = {[3] = 'three\nlines', ['3'] = 'string', [false] = true},
}
